(() => {
    "use strict";

    const MSXGfx = (window.MSXGfx = window.MSXGfx || {});

    const INITIAL_OFFSET = 1;
    const MAX_OFFSET = 32640;

    function eliasGammaBits(value) {
        let bits = 1;
        let v = value;
        while (v > 1) {
            bits += 2;
            v >>= 1;
        }
        return bits;
    }

    function createBlock(bits, index, offset, length, mode, chain) {
        return { bits, index, offset, length, mode, chain };
    }

    // Optimal ZX0 v2 forward compressor compatible with dzx0_standard.asm
    function compress(input) {
        const data = input instanceof Uint8Array ? input : new Uint8Array(input);
        const n = data.length;
        if (n === 0) return new Uint8Array(0);

        const maxAllowedOffset = Math.min(n - 1, MAX_OFFSET);
        const optimal = new Array(n).fill(null);
        const lastLiteral = new Array(maxAllowedOffset + 1).fill(null);
        const lastMatch = new Array(maxAllowedOffset + 1).fill(null);
        const matchLength = new Int32Array(maxAllowedOffset + 1);
        const bestLength = new Int32Array(n + 1);

        // Sentinel match before index 0 so initial literal run has zero mode-bit overhead (-1 + 1 = 0)
        lastMatch[INITIAL_OFFSET] = createBlock(-1, -1, INITIAL_OFFSET, 0, "new", null);

        for (let index = 0; index < n; index++) {
            const maxOffset = Math.min(index, MAX_OFFSET);
            let bestLengthSize = 1;

            // Default fallback for index = 0 (initial literal)
            if (index === 0) {
                const initLit = createBlock(eliasGammaBits(1) + 8, 0, INITIAL_OFFSET, 1, "literal", null);
                lastLiteral[INITIAL_OFFSET] = initLit;
                optimal[0] = initLit;
                continue;
            }

            for (let offset = 1; offset <= maxOffset; offset++) {
                if (data[index] === data[index - offset]) {
                    // Match at (index - offset): try copy from last offset and copy from new offset
                    const mLen = ++matchLength[offset];
                    let bestMatchForOffset = null;

                    if (lastLiteral[offset] !== null) {
                        const prevLit = lastLiteral[offset];
                        const copyLen = index - prevLit.index;
                        if (copyLen <= mLen) {
                            const copyBits = prevLit.bits + 1 + eliasGammaBits(copyLen);
                            bestMatchForOffset = createBlock(copyBits, index, offset, copyLen, "copy", prevLit);
                        }
                    }

                    if (mLen >= 2) {
                        if (bestLengthSize === 1) {
                            bestLengthSize = 2;
                            bestLength[2] = 2;
                        }
                        while (bestLengthSize < mLen) {
                            bestLengthSize++;
                            const prevBest = bestLength[bestLengthSize - 1];
                            const costPrev = optimal[index - prevBest].bits + eliasGammaBits(prevBest - 1);
                            const costCurr = optimal[index - bestLengthSize].bits + eliasGammaBits(bestLengthSize - 1);
                            bestLength[bestLengthSize] = costCurr <= costPrev ? bestLengthSize : prevBest;
                        }

                        const len = bestLength[mLen];
                        const newBits =
                            optimal[index - len].bits +
                            8 +
                            eliasGammaBits(((offset - 1) >> 7) + 1) +
                            eliasGammaBits(len - 1);

                        if (bestMatchForOffset === null || newBits < bestMatchForOffset.bits) {
                            bestMatchForOffset = createBlock(newBits, index, offset, len, "new", optimal[index - len]);
                        }
                    }

                    if (bestMatchForOffset !== null) {
                        lastMatch[offset] = bestMatchForOffset;
                        if (optimal[index] === null || bestMatchForOffset.bits < optimal[index].bits) {
                            optimal[index] = bestMatchForOffset;
                        }
                    }
                } else {
                    // Mismatch at this offset: extend previous match with a literal run
                    matchLength[offset] = 0;
                    if (lastMatch[offset] !== null) {
                        const prevMatch = lastMatch[offset];
                        const litLen = index - prevMatch.index;
                        const litBits = prevMatch.bits + 1 + eliasGammaBits(litLen) + (litLen * 8);
                        const litBlock = createBlock(
                            litBits,
                            index,
                            offset,
                            litLen,
                            "literal",
                            prevMatch.index < 0 ? null : prevMatch
                        );
                        lastLiteral[offset] = litBlock;
                        if (optimal[index] === null || litBits < optimal[index].bits) {
                            optimal[index] = litBlock;
                        }
                    }
                }
            }
        }

        // Reconstruct chosen block chain in forward order
        const chain = [];
        let cursor = optimal[n - 1];
        while (cursor !== null) {
            chain.push(cursor);
            cursor = cursor.chain;
        }
        chain.reverse();

        // Encode bitstream
        const output = [];
        let bitIndex = -1;
        let bitMask = 0;

        function writeByte(byteVal) {
            output.push(byteVal & 0xff);
        }

        function writeBit(bitVal) {
            if (bitMask === 0) {
                bitMask = 128;
                bitIndex = output.length;
                output.push(0);
            }
            if (bitVal) {
                output[bitIndex] |= bitMask;
            }
            bitMask >>= 1;
        }

        function writeInterlacedEliasGamma(value, backtrack, invertMode) {
            let i = 1;
            while ((i << 1) <= value) {
                i <<= 1;
            }
            i >>= 1;

            let first = true;
            while (i > 0) {
                if (!backtrack || !first) {
                    writeBit(0);
                }
                first = false;
                const bit = (value & i) !== 0 ? 1 : 0;
                writeBit(invertMode ? (bit ^ 1) : bit);
                i >>= 1;
            }

            if (!backtrack || value > 1) {
                writeBit(1);
            }
        }

        let pos = 0;
        for (let bIdx = 0; bIdx < chain.length; bIdx++) {
            const block = chain[bIdx];
            if (block.mode === "literal") {
                if (bIdx > 0) {
                    writeBit(0);
                }
                writeInterlacedEliasGamma(block.length, false, false);
                for (let k = 0; k < block.length; k++) {
                    writeByte(data[pos++]);
                }
            } else if (block.mode === "copy") {
                writeBit(0);
                writeInterlacedEliasGamma(block.length, false, false);
                pos += block.length;
            } else {
                writeBit(1);
                writeInterlacedEliasGamma(((block.offset - 1) >> 7) + 1, false, true);
                const lsb = ((~(block.offset - 1) & 127) << 1) | (block.length === 2 ? 1 : 0);
                writeByte(lsb);
                if (block.length > 2) {
                    writeInterlacedEliasGamma(block.length - 1, true, false);
                }
                pos += block.length;
            }
        }

        // End-of-stream marker (offset_msb = 256)
        writeBit(1);
        writeInterlacedEliasGamma(256, false, true);

        return new Uint8Array(output);
    }

    // Exact simulation of dzx0_standard.asm for round-trip verification
    function decompress(zx0Bytes) {
        const src = zx0Bytes instanceof Uint8Array ? zx0Bytes : new Uint8Array(zx0Bytes);
        if (src.length === 0) return new Uint8Array(0);

        const out = [];
        let srcPos = 0;
        let bitReg = 0x80;
        let lastOffset = 1;

        function nextBitPlain() {
            const carry = (bitReg >> 7) & 1;
            bitReg = (bitReg << 1) & 0xff;
            return carry;
        }

        function nextBitLoop() {
            let carry = (bitReg >> 7) & 1;
            bitReg = (bitReg << 1) & 0xff;
            if (bitReg === 0) {
                if (srcPos >= src.length) {
                    throw new Error("ZX0 stream truncated while reloading bit buffer");
                }
                const nextByte = src[srcPos++];
                const newCarry = (nextByte >> 7) & 1;
                bitReg = ((nextByte << 1) | carry) & 0xff;
                carry = newCarry;
            }
            return carry;
        }

        function readEliasLoop(initialVal) {
            let val = initialVal;
            while (nextBitLoop() === 0) {
                const bit = nextBitPlain();
                val = (val << 1) | bit;
            }
            return val;
        }

        function readElias() {
            return readEliasLoop(1);
        }

        function readEliasBacktrack() {
            const firstBit = nextBitPlain();
            return readEliasLoop((1 << 1) | firstBit);
        }

        let state = "literals";
        while (true) {
            if (state === "literals") {
                const len = readElias();
                for (let i = 0; i < len; i++) {
                    if (srcPos >= src.length) {
                        throw new Error("ZX0 stream truncated in literal block");
                    }
                    out.push(src[srcPos++]);
                }
                state = nextBitPlain() === 1 ? "new_offset" : "copy_last";
            } else if (state === "copy_last") {
                const len = readElias();
                for (let i = 0; i < len; i++) {
                    out.push(out[out.length - lastOffset]);
                }
                state = nextBitPlain() === 1 ? "new_offset" : "literals";
            } else {
                // new_offset
                const cVal = (readEliasLoop(0xfe) + 1) & 0xff;
                if (cVal === 0) {
                    break;
                }
                if (srcPos >= src.length) {
                    throw new Error("ZX0 stream truncated reading offset LSB");
                }
                const lsbRaw = src[srcPos++];
                const bShifted = ((0x80 | (cVal >> 1)) & 0xff);
                const cFromB = cVal & 1;
                const lsbCarry = lsbRaw & 1;
                const cShifted = ((cFromB << 7) | (lsbRaw >> 1)) & 0xff;
                const signedOffset = ((bShifted << 8) | cShifted) - 0x10000;
                lastOffset = -signedOffset;

                const len = lsbCarry === 1 ? 1 : readEliasBacktrack();
                const copyLen = len + 1;
                for (let i = 0; i < copyLen; i++) {
                    out.push(out[out.length - lastOffset]);
                }
                state = nextBitPlain() === 1 ? "new_offset" : "literals";
            }
        }

        return new Uint8Array(out);
    }

    function verify(original, compressed) {
        try {
            const orig = original instanceof Uint8Array ? original : new Uint8Array(original);
            const restored = decompress(compressed);
            if (orig.length !== restored.length) return false;
            for (let i = 0; i < orig.length; i++) {
                if (orig[i] !== restored[i]) return false;
            }
            return true;
        } catch (_err) {
            return false;
        }
    }

    MSXGfx.ZX0 = {
        compress,
        decompress,
        verify
    };
})();
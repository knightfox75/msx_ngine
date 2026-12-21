(() => {
    "use strict";

    const MSXGfx = (window.MSXGfx = window.MSXGfx || {});

    function formatHexByte(b) {
        return "$" + (b & 0xff).toString(16).padStart(2, "0");
    }

    function formatHexWordBE(w) {
        const hi = (w >> 8) & 0xff;
        const lo = w & 0xff;
        return `${formatHexByte(hi)}, ${formatHexByte(lo)}`;
    }

    function formatDbLines(bytes, perLine = 8) {
        const lines = [];
        for (let i = 0; i < bytes.length; i += perLine) {
            const slice = [];
            const end = Math.min(i + perLine, bytes.length);
            for (let j = i; j < end; j++) {
                slice.push(formatHexByte(bytes[j]));
            }
            lines.push(`db ${slice.join(", ")}`);
        }
        return lines.join("\n");
    }

    function sanitizeLabel(raw) {
        const clean = (raw || "ASSET")
            .toUpperCase()
            .replace(/[^A-Z0-9_]/g, "_")
            .replace(/^_+/, "")
            .replace(/_+/g, "_");
        return clean.length > 0 ? clean : "ASSET";
    }

    // Extracts exact MSX palette indices from uncompressed 4bpp/8bpp indexed BMP files
    function parseIndexedBmp(arrayBuffer) {
        if (!arrayBuffer || arrayBuffer.byteLength < 54) return null;
        const view = new DataView(arrayBuffer);
        if (view.getUint8(0) !== 0x42 || view.getUint8(1) !== 0x4d) return null;

        const dataOffset = view.getUint32(10, true);
        const headerSize = view.getUint32(14, true);
        const width = view.getInt32(18, true);
        const heightSigned = view.getInt32(22, true);
        const bpp = view.getUint16(28, true);
        const compression = view.getUint32(30, true);
        const colorsUsedRaw = view.getUint32(46, true);

        if ((bpp !== 4 && bpp !== 8) || compression !== 0 || width <= 0 || heightSigned === 0) {
            return null;
        }

        const height = Math.abs(heightSigned);
        const topDown = heightSigned < 0;
        const numColors = colorsUsedRaw > 0 ? colorsUsedRaw : (1 << bpp);
        const paletteStart = 14 + headerSize;

        if (numColors < 16 || paletteStart + 16 * 4 > arrayBuffer.byteLength) {
            return null;
        }

        const bmpPal = [];
        for (let i = 0; i < 16; i++) {
            const off = paletteStart + i * 4;
            bmpPal.push({
                b: view.getUint8(off),
                g: view.getUint8(off + 1),
                r: view.getUint8(off + 2)
            });
        }

        const isBlack = (c) => c.r < 32 && c.g < 32 && c.b < 32;
        const isWhite = (c) => c.r > 224 && c.g > 224 && c.b > 224;

        let mapIndex = null;
        let mappingMode = "";

        if (isBlack(bmpPal[0]) && isWhite(bmpPal[14])) {
            // NightFox Photoshop MSX palette: 0..14 -> MSX 1..15, 15 -> Transparent (0)
            mappingMode = "BMP Indexed (0-14 -> MSX 1-15)";
            mapIndex = (idx) => (idx >= 0 && idx <= 14 ? idx + 1 : 0);
        } else if (isBlack(bmpPal[1]) && isWhite(bmpPal[15])) {
            // Standard 0-based MSX palette: 0 -> Transparent, 1..15 -> MSX 1..15
            mappingMode = "BMP Indexed (1-15 -> MSX 1-15)";
            mapIndex = (idx) => (idx >= 0 && idx <= 15 ? idx : 0);
        } else {
            return null;
        }

        const bytes = new Uint8Array(arrayBuffer);
        const rowStride = Math.floor((width * bpp + 31) / 32) * 4;
        if (dataOffset + rowStride * height > bytes.length) {
            return null;
        }

        const msxIndices = new Uint8Array(width * height);
        for (let y = 0; y < height; y++) {
            const srcY = topDown ? y : (height - 1 - y);
            const rowOff = dataOffset + srcY * rowStride;
            for (let x = 0; x < width; x++) {
                let rawIdx = 0;
                if (bpp === 8) {
                    rawIdx = bytes[rowOff + x];
                } else {
                    const packed = bytes[rowOff + (x >> 1)];
                    rawIdx = (x & 1) === 0 ? (packed >> 4) & 0x0f : packed & 0x0f;
                }
                msxIndices[y * width + x] = mapIndex(rawIdx);
            }
        }

        return {
            width,
            height,
            bpp,
            mappingMode,
            msxIndices
        };
    }

    function convertScreen2(imageData, options) {
        const { Palette, ZX0 } = MSXGfx;
        const width = 256;
        const height = 192;
        const src = imageData.data;

        const quantizePalette = Palette.QUANTIZE;
        const previewPalette = Palette.getPalette(options.palettePreset);
        const indexedPixels =
            options.indexedPixels && options.indexedPixels.length === width * height
                ? options.indexedPixels
                : null;

        const dedupTiles = options.dedupTiles !== false;
        const prefix = sanitizeLabel(options.labelPrefix || "BG_ASSET");

        const previewRgba = new Uint8ClampedArray(width * height * 4);
        const clashSlivers = [];

        const chrBanks = [];
        const clrBanks = [];
        const namBanks = [];
        const tileCounts = [];

        for (let bank = 0; bank < 3; bank++) {
            const chrList = [];
            const clrList = [];
            const nam = new Uint8Array(256);
            const tileMap = new Map();
            let tileCount = 0;

            for (let tileRow = 0; tileRow < 8; tileRow++) {
                const baseY = bank * 64 + tileRow * 8;
                for (let tileCol = 0; tileCol < 32; tileCol++) {
                    const baseX = tileCol * 8;
                    const tileChr = new Uint8Array(8);
                    const tileClr = new Uint8Array(8);

                    for (let y = 0; y < 8; y++) {
                        let sliver;
                        if (indexedPixels !== null) {
                            const idxOff = (baseY + y) * width + baseX;
                            const rowIndices = indexedPixels.subarray(idxOff, idxOff + 8);
                            sliver = Palette.quantizeSliver8x1FromIndices(rowIndices, quantizePalette);
                        } else {
                            const rowOffset = ((baseY + y) * width + baseX) * 4;
                            const rowRgba = src.subarray(rowOffset, rowOffset + 32);
                            sliver = Palette.quantizeSliver8x1(rowRgba, quantizePalette);
                        }

                        tileChr[y] = sliver.pattern;
                        tileClr[y] = sliver.colorByte;

                        if (sliver.hasClash) {
                            clashSlivers.push({ x: baseX, y: baseY + y });
                        }

                        for (let x = 0; x < 8; x++) {
                            const c = previewPalette[sliver.quantizedIndices[x]];
                            const dstOff = ((baseY + y) * width + (baseX + x)) * 4;
                            previewRgba[dstOff] = c.r;
                            previewRgba[dstOff + 1] = c.g;
                            previewRgba[dstOff + 2] = c.b;
                            previewRgba[dstOff + 3] = 255;
                        }
                    }

                    let assignedIdx = -1;
                    if (dedupTiles) {
                        let key = "";
                        for (let i = 0; i < 8; i++) key += tileChr[i].toString(16).padStart(2, "0");
                        for (let i = 0; i < 8; i++) key += tileClr[i].toString(16).padStart(2, "0");

                        if (tileMap.has(key)) {
                            assignedIdx = tileMap.get(key);
                        } else {
                            assignedIdx = tileCount++;
                            tileMap.set(key, assignedIdx);
                            for (let i = 0; i < 8; i++) chrList.push(tileChr[i]);
                            for (let i = 0; i < 8; i++) clrList.push(tileClr[i]);
                        }
                    } else {
                        assignedIdx = tileCount++;
                        for (let i = 0; i < 8; i++) chrList.push(tileChr[i]);
                        for (let i = 0; i < 8; i++) clrList.push(tileClr[i]);
                    }

                    nam[tileRow * 32 + tileCol] = assignedIdx & 0xff;
                }
            }

            chrBanks.push(new Uint8Array(chrList));
            clrBanks.push(new Uint8Array(clrList));
            namBanks.push(nam);
            tileCounts.push(tileCount);
        }

        const sections = [
            { name: "CHR_0", group: "CHR", bank: 0, raw: chrBanks[0] },
            { name: "CHR_1", group: "CHR", bank: 1, raw: chrBanks[1] },
            { name: "CHR_2", group: "CHR", bank: 2, raw: chrBanks[2] },
            { name: "CLR_0", group: "CLR", bank: 0, raw: clrBanks[0] },
            { name: "CLR_1", group: "CLR", bank: 1, raw: clrBanks[1] },
            { name: "CLR_2", group: "CLR", bank: 2, raw: clrBanks[2] },
            { name: "NAM_0", group: "NAM", bank: 0, raw: namBanks[0] },
            { name: "NAM_1", group: "NAM", bank: 1, raw: namBanks[1] },
            { name: "NAM_2", group: "NAM", bank: 2, raw: namBanks[2] }
        ];

        let rawTotal = 0;
        let outTotal = 0;
        let allVerified = true;

        for (const sec of sections) {
            rawTotal += sec.raw.length;
            sec.encoded = ZX0.compress(sec.raw);
            sec.verified = ZX0.verify(sec.raw, sec.encoded);
            if (!sec.verified) allVerified = false;
            outTotal += sec.encoded.length;
        }

        const lines = [];
        lines.push(";************************************************************");
        lines.push(";*    MSX SCREEN 2 Image Data (N'gine)");
        lines.push(`;*    Label prefix: ${prefix}`);
        lines.push(";*    Size: 256x192 pixels");
        lines.push(";*    Compression: ZX0 (NGN_BACKGROUND_CREATE_ZX0)");
        lines.push(`;*    Uncompressed data: ${rawTotal} bytes`);
        lines.push(`;*    Total output data: ${outTotal} bytes`);
        lines.push(";************************************************************");
        lines.push("");
        lines.push(`${prefix}_IMAGE:`);
        lines.push("");

        let lastGroup = "";
        for (const sec of sections) {
            if (sec.group !== lastGroup) {
                lines.push(`; --- ${sec.group} Data ---`);
                lastGroup = sec.group;
            }
            const unitLabel = sec.group === "NAM" ? "entries" : "tiles";
            const countVal = sec.group === "NAM" ? 256 : tileCounts[sec.bank];
            lines.push(`; Bank ${sec.bank}: ${String(countVal).padStart(3, "0")} ${unitLabel}, raw ${sec.raw.length} bytes [${formatHexWordBE(sec.raw.length).replace(", ", "")}] -> ZX0 ${sec.encoded.length} bytes`);
            lines.push(`${prefix}_${sec.name}:`);
            lines.push(formatDbLines(sec.encoded));
            lines.push("");
        }

        return {
            mode: "bg_scr2",
            previewWidth: width,
            previewHeight: height,
            previewRgba,
            clashSlivers,
            rawTotal,
            outTotal,
            verified: allVerified,
            asmText: lines.join("\n")
        };
    }

    function isPixelTransparent(rgba, offset, mode, autoBgRgb) {
        const r = rgba[offset];
        const g = rgba[offset + 1];
        const b = rgba[offset + 2];
        const a = rgba[offset + 3];

        if (a < 128) return true;
        if (mode === "alpha") return false;
        if (mode === "black") return r === 0 && g === 0 && b === 0;
        if (mode === "magenta") return r >= 240 && g <= 16 && b >= 240;

        if (autoBgRgb !== null) {
            return r === autoBgRgb[0] && g === autoBgRgb[1] && b === autoBgRgb[2];
        }
        return false;
    }

    function convertSprites(imageData, options) {
        const { ZX0 } = MSXGfx;
        const sprSize = options.size === 8 ? 8 : 16;
        const layout = options.layout || "vertical";
        const transMode = options.transMode || "auto";
        const prefix = sanitizeLabel(options.labelPrefix || "SPRITE_ASSET");

        const width = imageData.width;
        const height = imageData.height;
        const src = imageData.data;
        const indexedPixels =
            options.indexedPixels && options.indexedPixels.length === width * height
                ? options.indexedPixels
                : null;

        let hasAlphaTrans = false;
        for (let i = 3; i < src.length; i += 4) {
            if (src[i] < 128) {
                hasAlphaTrans = true;
                break;
            }
        }
        const autoBgRgb = !hasAlphaTrans && src.length >= 4 ? [src[0], src[1], src[2]] : null;

        const frames = [];
        const cols = Math.max(1, Math.floor(width / sprSize));
        const rows = Math.max(1, Math.floor(height / sprSize));

        if (layout === "vertical") {
            for (let r = 0; r < rows; r++) {
                frames.push({ x: 0, y: r * sprSize });
            }
        } else if (layout === "horizontal") {
            for (let c = 0; c < cols; c++) {
                frames.push({ x: c * sprSize, y: 0 });
            }
        } else {
            for (let r = 0; r < rows; r++) {
                for (let c = 0; c < cols; c++) {
                    frames.push({ x: c * sprSize, y: r * sprSize });
                }
            }
        }

        const bytesPerFrame = sprSize === 16 ? 32 : 8;
        const rawBytes = new Uint8Array(frames.length * bytesPerFrame);
        const previewRgba = new Uint8ClampedArray(width * height * 4);

        function encode8x8Block(frameX, frameY, dstOffset) {
            for (let y = 0; y < 8; y++) {
                const py = frameY + y;
                let rowByte = 0;
                for (let x = 0; x < 8; x++) {
                    const px = frameX + x;
                    if (px < width && py < height) {
                        const pixIdx = py * width + px;
                        const off = pixIdx * 4;
                        let trans;
                        if (indexedPixels !== null && transMode === "auto") {
                            trans = indexedPixels[pixIdx] === 0;
                        } else {
                            trans = isPixelTransparent(src, off, transMode, autoBgRgb);
                        }
                        if (!trans) {
                            rowByte |= (1 << (7 - x));
                            previewRgba[off] = 255;
                            previewRgba[off + 1] = 255;
                            previewRgba[off + 2] = 255;
                            previewRgba[off + 3] = 255;
                        }
                    }
                }
                rawBytes[dstOffset + y] = rowByte;
            }
        }

        for (let f = 0; f < frames.length; f++) {
            const { x, y } = frames[f];
            const baseDst = f * bytesPerFrame;
            if (sprSize === 8) {
                encode8x8Block(x, y, baseDst);
            } else {
                encode8x8Block(x, y, baseDst);
                encode8x8Block(x, y + 8, baseDst + 8);
                encode8x8Block(x + 8, y, baseDst + 16);
                encode8x8Block(x + 8, y + 8, baseDst + 24);
            }
        }

        const rawTotal = rawBytes.length;
        const encoded = ZX0.compress(rawBytes);
        const verified = ZX0.verify(rawBytes, encoded);
        const outTotal = encoded.length;

        const lines = [];
        lines.push(";************************************************************");
        lines.push(`;*    MSX Sprite Data (${sprSize}x${sprSize} - N'gine)`);
        lines.push(`;*    Label prefix: ${prefix}`);
        lines.push(`;*    Frames: ${String(frames.length).padStart(2, "0")}`);
        lines.push(";*    Compression: ZX0 (NGN_SPRITE_LOAD_DATA_ZX0)");
        lines.push(`;*    Uncompressed data: ${rawTotal} bytes`);
        lines.push(`;*    Total output data: ${outTotal} bytes`);
        lines.push(";************************************************************");
        lines.push("");
        lines.push(`${prefix}_SPRITE:`);
        lines.push(formatDbLines(encoded));
        lines.push("");

        return {
            mode: sprSize === 8 ? "spr_8x8" : "spr_16x16",
            previewWidth: width,
            previewHeight: height,
            previewRgba,
            clashSlivers: [],
            rawTotal,
            outTotal,
            verified,
            asmText: lines.join("\n")
        };
    }

    function parseAsmNumber(token) {
        const t = token.trim().toLowerCase();
        if (!t) return null;
        if (t.startsWith("$")) return parseInt(t.slice(1), 16);
        if (t.startsWith("0x")) return parseInt(t.slice(2), 16);
        if (t.endsWith("h")) return parseInt(t.slice(0, -1), 16);
        if (t.endsWith("b") && /^[01]+b$/.test(t)) return parseInt(t.slice(0, -1), 2);
        if (/^\d+$/.test(t)) return parseInt(t, 10);
        return null;
    }

    function parseAsmSections(asmText) {
        const sections = new Map();
        let currentLabel = "_ROOT";
        sections.set(currentLabel, []);

        const lines = asmText.split(/\r?\n/);
        for (const rawLine of lines) {
            const line = rawLine.split(";")[0].trim();
            if (!line) continue;

            const labelMatch = line.match(/^([A-Za-z0-9_@.]+):(.*)$/);
            let rest = line;
            if (labelMatch) {
                currentLabel = labelMatch[1].toUpperCase();
                if (!sections.has(currentLabel)) {
                    sections.set(currentLabel, []);
                }
                rest = labelMatch[2].trim();
            }

            const dbMatch = rest.match(/^\.?db\s+(.+)$/i);
            if (dbMatch) {
                const tokens = dbMatch[1].split(",");
                const bucket = sections.get(currentLabel);
                for (const tok of tokens) {
                    const val = parseAsmNumber(tok);
                    if (val !== null && !Number.isNaN(val)) {
                        bucket.push(val & 0xff);
                    }
                }
            }
        }
        return sections;
    }

    function detectAsmCompression(asmText) {
        if (/Compression:\s*ZX0|NGN_BACKGROUND_CREATE_ZX0|NGN_SPRITE_LOAD_DATA_ZX0/i.test(asmText)) {
            return "zx0";
        }
        if (/Compression:\s*Raw|NGN_BACKGROUND_CREATE\b|NGN_SPRITE_LOAD_DATA\b/i.test(asmText)) {
            return "raw";
        }
        return "auto";
    }

    function decodeRawSection(bytes) {
        if (bytes.length < 2) {
            throw new Error("Invalid Raw .ASM section (missing 2-byte size header).");
        }
        const rawSize = (bytes[0] << 8) | bytes[1];
        if (rawSize === 0 || 2 + rawSize > bytes.length) {
            throw new Error("Invalid Raw .ASM section size.");
        }
        return new Uint8Array(bytes.slice(2, 2 + rawSize));
    }

    function decodeAsmSection(bytes, compressionHint, validator = null) {
        const { ZX0 } = MSXGfx;

        if (compressionHint === "zx0") {
            return { data: ZX0.decompress(bytes), format: "ZX0" };
        }
        if (compressionHint === "raw") {
            return { data: decodeRawSection(bytes), format: "Raw" };
        }

        try {
            const decodedZx0 = ZX0.decompress(bytes);
            if (!validator || validator(decodedZx0)) {
                return { data: decodedZx0, format: "ZX0" };
            }
        } catch (_err) {
            // Fall through to Raw check
        }

        if (bytes.length >= 2) {
            const rawSize = (bytes[0] << 8) | bytes[1];
            if (rawSize > 0 && 2 + rawSize === bytes.length) {
                const decodedRaw = new Uint8Array(bytes.slice(2, 2 + rawSize));
                if (!validator || validator(decodedRaw)) {
                    return { data: decodedRaw, format: "Raw" };
                }
            }
        }

        throw new Error("Could not decode .ASM section as ZX0 or Raw.");
    }

    function importAsm(asmText, palettePreset = "msx1") {
        if (/Compresion RLE/i.test(asmText)) {
            throw new Error("Legacy N'gine RLE .ASM format is no longer supported. Load the original image or a modern ZX0/Raw .ASM file.");
        }

        const { Palette } = MSXGfx;
        const palette = Palette.getPalette(palettePreset);
        const sections = parseAsmSections(asmText);
        const keys = Array.from(sections.keys());
        const compressionHint = detectAsmCompression(asmText);

        const chrKeys = [0, 1, 2].map((b) => keys.find((k) => k.endsWith(`_CHR_${b}`)));
        const clrKeys = [0, 1, 2].map((b) => keys.find((k) => k.endsWith(`_CLR_${b}`)));
        const namKeys = [0, 1, 2].map((b) => keys.find((k) => k.endsWith(`_NAM_${b}`)));

        if (chrKeys.every(Boolean) && clrKeys.every(Boolean) && namKeys.every(Boolean)) {
            const prefix = chrKeys[0].replace(/_CHR_0$/, "");
            const nam0 = sections.get(namKeys[0]);
            if (nam0.length >= 4 && ((nam0[0] << 8) | nam0[1]) === 256 && ((nam0[2] << 8) | nam0[3]) + 4 === nam0.length) {
                throw new Error("Legacy N'gine RLE .ASM format is no longer supported. Load the original image or a modern ZX0/Raw .ASM file.");
            }

            const nam0Decoded = decodeAsmSection(nam0, compressionHint, (d) => d.length === 256);
            const resolvedHint = nam0Decoded.format === "ZX0" ? "zx0" : "raw";

            let sourceBytes = 0;
            const chr = chrKeys.map((k) => {
                const arr = sections.get(k);
                sourceBytes += arr.length;
                return decodeAsmSection(arr, resolvedHint).data;
            });
            const clr = clrKeys.map((k) => {
                const arr = sections.get(k);
                sourceBytes += arr.length;
                return decodeAsmSection(arr, resolvedHint).data;
            });
            const nam = namKeys.map((k) => {
                const arr = sections.get(k);
                sourceBytes += arr.length;
                return decodeAsmSection(arr, resolvedHint).data;
            });

            const rgba = new Uint8ClampedArray(256 * 192 * 4);
            const indexedPixels = new Uint8Array(256 * 192);

            for (let bank = 0; bank < 3; bank++) {
                for (let row = 0; row < 8; row++) {
                    for (let col = 0; col < 32; col++) {
                        const tileIdx = nam[bank][row * 32 + col] || 0;
                        const tileOff = tileIdx * 8;
                        for (let y = 0; y < 8; y++) {
                            const pat = chr[bank][tileOff + y] || 0;
                            const colByte = clr[bank][tileOff + y] || 0x11;
                            const fgIdx = ((colByte >> 4) & 0x0f) || 1;
                            const bgIdx = (colByte & 0x0f) || 1;
                            const fg = palette[fgIdx];
                            const bg = palette[bgIdx];

                            const py = bank * 64 + row * 8 + y;
                            for (let x = 0; x < 8; x++) {
                                const isFg = (pat & (1 << (7 - x))) !== 0;
                                const c = isFg ? fg : bg;
                                const pixPos = py * 256 + col * 8 + x;
                                const off = pixPos * 4;
                                indexedPixels[pixPos] = isFg ? fgIdx : bgIdx;
                                rgba[off] = c.r;
                                rgba[off + 1] = c.g;
                                rgba[off + 2] = c.b;
                                rgba[off + 3] = 255;
                            }
                        }
                    }
                }
            }

            return {
                assetType: "bg_scr2",
                labelPrefix: prefix,
                sourceBytes,
                formatNote: `ASM ${nam0Decoded.format}`,
                indexedPixels,
                imageData: new ImageData(rgba, 256, 192)
            };
        }

        const sprKey = keys.find((k) => k.endsWith("_SPRITE") && sections.get(k).length >= 2);
        if (sprKey) {
            const arr = sections.get(sprKey);
            const prefix = sprKey.replace(/_SPRITE$/, "");
            const decodedSpr = decodeAsmSection(arr, compressionHint, (d) => d.length >= 8 && d.length % 8 === 0);
            const data = decodedSpr.data;

            let sprSize;
            if (/MSX Sprite Data\s*\(\s*8x8\b/i.test(asmText)) {
                sprSize = 8;
            } else if (/MSX Sprite Data\s*\(\s*16x16\b/i.test(asmText)) {
                sprSize = 16;
            } else {
                sprSize = data.length >= 32 && data.length % 32 === 0 ? 16 : 8;
            }

            if (sprSize === 16) {
                if (data.length < 32 || data.length % 32 !== 0) {
                    throw new Error("Invalid 16x16 sprite .ASM byte length.");
                }
                const frameCount = data.length / 32;
                const width = 16;
                const height = frameCount * 16;
                const rgba = new Uint8ClampedArray(width * height * 4);
                const indexedPixels = new Uint8Array(width * height);

                const drawBlock = (baseIdx, bx, by) => {
                    for (let y = 0; y < 8; y++) {
                        const rowByte = data[baseIdx + y] || 0;
                        for (let x = 0; x < 8; x++) {
                            if ((rowByte & (1 << (7 - x))) !== 0) {
                                const pixPos = (by + y) * width + (bx + x);
                                const off = pixPos * 4;
                                indexedPixels[pixPos] = 15;
                                rgba[off] = 255;
                                rgba[off + 1] = 255;
                                rgba[off + 2] = 255;
                                rgba[off + 3] = 255;
                            }
                        }
                    }
                };

                for (let f = 0; f < frameCount; f++) {
                    const fy = f * 16;
                    const base = f * 32;
                    drawBlock(base, 0, fy);
                    drawBlock(base + 8, 0, fy + 8);
                    drawBlock(base + 16, 8, fy);
                    drawBlock(base + 24, 8, fy + 8);
                }

                return {
                    assetType: "spr_16x16",
                    labelPrefix: prefix,
                    sourceBytes: arr.length,
                    formatNote: `ASM ${decodedSpr.format}`,
                    indexedPixels,
                    imageData: new ImageData(rgba, width, height)
                };
            }

            if (data.length < 8 || data.length % 8 !== 0) {
                throw new Error("Invalid 8x8 sprite .ASM byte length.");
            }
            const frameCount = data.length / 8;
            const width = 8;
            const height = frameCount * 8;
            const rgba = new Uint8ClampedArray(width * height * 4);
            const indexedPixels = new Uint8Array(width * height);

            for (let f = 0; f < frameCount; f++) {
                const fy = f * 8;
                const base = f * 8;
                for (let y = 0; y < 8; y++) {
                    const rowByte = data[base + y] || 0;
                    for (let x = 0; x < 8; x++) {
                        if ((rowByte & (1 << (7 - x))) !== 0) {
                            const pixPos = (fy + y) * width + x;
                            const off = pixPos * 4;
                            indexedPixels[pixPos] = 15;
                            rgba[off] = 255;
                            rgba[off + 1] = 255;
                            rgba[off + 2] = 255;
                            rgba[off + 3] = 255;
                        }
                    }
                }
            }

            return {
                assetType: "spr_8x8",
                labelPrefix: prefix,
                sourceBytes: arr.length,
                formatNote: `ASM ${decodedSpr.format}`,
                indexedPixels,
                imageData: new ImageData(rgba, width, height)
            };
        }

        throw new Error("Unrecognized .ASM format. Expected SCREEN 2 (_CHR_x/_CLR_x/_NAM_x) or _SPRITE data.");
    }

    MSXGfx.Converter = {
        parseIndexedBmp,
        convertScreen2,
        convertSprites,
        importAsm
    };
})();
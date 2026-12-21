(() => {
    "use strict";

    const MSXGfx = (window.MSXGfx = window.MSXGfx || {});

    // MSX1 VDP palette (TMS9918A / TMS9929A BT.601 YCbCr->RGB, matching openMSX)
    const PALETTE_MSX1 = Object.freeze([
        Object.freeze({ index: 0,  name: "Transparent",  r: 0,   g: 0,   b: 0   }),
        Object.freeze({ index: 1,  name: "Black",        r: 0,   g: 9,   b: 0   }),
        Object.freeze({ index: 2,  name: "Medium Green", r: 0,   g: 241, b: 0   }),
        Object.freeze({ index: 3,  name: "Light Green",  r: 51,  g: 251, b: 65  }),
        Object.freeze({ index: 4,  name: "Dark Blue",    r: 66,  g: 76,  b: 255 }),
        Object.freeze({ index: 5,  name: "Light Blue",   r: 112, g: 110, b: 255 }),
        Object.freeze({ index: 6,  name: "Dark Red",     r: 238, g: 76,  b: 29  }),
        Object.freeze({ index: 7,  name: "Cyan",         r: 8,   g: 255, b: 255 }),
        Object.freeze({ index: 8,  name: "Medium Red",   r: 255, g: 78,  b: 31  }),
        Object.freeze({ index: 9,  name: "Light Red",    r: 255, g: 103, b: 110 }),
        Object.freeze({ index: 10, name: "Dark Yellow",  r: 211, g: 213, b: 0   }),
        Object.freeze({ index: 11, name: "Light Yellow", r: 228, g: 221, b: 53  }),
        Object.freeze({ index: 12, name: "Dark Green",   r: 0,   g: 209, b: 0   }),
        Object.freeze({ index: 13, name: "Magenta",      r: 219, g: 79,  b: 211 }),
        Object.freeze({ index: 14, name: "Gray",         r: 192, g: 213, b: 189 }),
        Object.freeze({ index: 15, name: "White",        r: 243, g: 255, b: 240 })
    ]);

    // MSX2 VDP default palette (V9938 3-bit-per-channel RGB, matching Photoshop MSX palette)
    const PALETTE_MSX2 = Object.freeze([
        Object.freeze({ index: 0,  name: "Transparent",  r: 0,   g: 0,   b: 0   }),
        Object.freeze({ index: 1,  name: "Black",        r: 0,   g: 0,   b: 0   }),
        Object.freeze({ index: 2,  name: "Medium Green", r: 36,  g: 219, b: 36  }),
        Object.freeze({ index: 3,  name: "Light Green",  r: 109, g: 255, b: 109 }),
        Object.freeze({ index: 4,  name: "Dark Blue",    r: 36,  g: 36,  b: 219 }),
        Object.freeze({ index: 5,  name: "Light Blue",   r: 73,  g: 109, b: 255 }),
        Object.freeze({ index: 6,  name: "Dark Red",     r: 182, g: 36,  b: 36  }),
        Object.freeze({ index: 7,  name: "Cyan",         r: 73,  g: 219, b: 255 }),
        Object.freeze({ index: 8,  name: "Medium Red",   r: 255, g: 36,  b: 36  }),
        Object.freeze({ index: 9,  name: "Light Red",    r: 255, g: 109, b: 109 }),
        Object.freeze({ index: 10, name: "Dark Yellow",  r: 219, g: 219, b: 36  }),
        Object.freeze({ index: 11, name: "Light Yellow", r: 219, g: 219, b: 146 }),
        Object.freeze({ index: 12, name: "Dark Green",   r: 36,  g: 146, b: 36  }),
        Object.freeze({ index: 13, name: "Magenta",      r: 219, g: 73,  b: 182 }),
        Object.freeze({ index: 14, name: "Gray",         r: 182, g: 182, b: 182 }),
        Object.freeze({ index: 15, name: "White",        r: 255, g: 255, b: 255 })
    ]);

    // Fixed 15-color + transparent reference palette used when quantizing 24-bit RGB images
    const PALETTE_QUANTIZE = PALETTE_MSX2;

    const PALETTES = Object.freeze({
        msx1: PALETTE_MSX1,
        msx2: PALETTE_MSX2
    });

    function getPalette(preset) {
        return PALETTES[preset] || PALETTE_MSX1;
    }

    function colorDistanceSq(r1, g1, b1, r2, g2, b2) {
        const dr = r1 - r2;
        const dg = g1 - g2;
        const db = b1 - b2;
        return (2 * dr * dr) + (4 * dg * dg) + (3 * db * db);
    }

    function nearestColorIndex(r, g, b, allowZero = false, palette = PALETTE_QUANTIZE) {
        const start = allowZero ? 0 : 1;
        let bestIdx = start;
        let bestDist = Infinity;

        for (let i = start; i < 16; i++) {
            const c = palette[i];
            const dist = colorDistanceSq(r, g, b, c.r, c.g, c.b);
            if (dist < bestDist) {
                bestDist = dist;
                bestIdx = i;
                if (dist === 0) break;
            }
        }
        return bestIdx;
    }

    // Encodes an 8-pixel sliver from exact MSX color indices (1..15)
    function quantizeSliver8x1FromIndices(rawIndices, palette = PALETTE_QUANTIZE) {
        const indices = new Uint8Array(8);
        const uniqueSet = new Set();

        for (let x = 0; x < 8; x++) {
            const idx = rawIndices[x] >= 1 && rawIndices[x] <= 15 ? rawIndices[x] : 1;
            indices[x] = idx;
            uniqueSet.add(idx);
        }

        const unique = Array.from(uniqueSet);
        if (unique.length === 1) {
            const c = unique[0];
            return {
                pattern: 0x00,
                fg: c,
                bg: c,
                colorByte: ((c << 4) | c) & 0xff,
                hasClash: false,
                quantizedIndices: indices
            };
        }

        let bg = 1;
        let fg = 1;
        let hasClash = false;

        if (unique.length === 2) {
            bg = Math.min(unique[0], unique[1]);
            fg = Math.max(unique[0], unique[1]);
        } else {
            hasClash = true;
            let bestErr = Infinity;

            for (let i = 0; i < unique.length; i++) {
                for (let j = i + 1; j < unique.length; j++) {
                    const c0 = palette[unique[i]];
                    const c1 = palette[unique[j]];
                    let totalErr = 0;

                    for (let x = 0; x < 8; x++) {
                        const px = palette[indices[x]];
                        const d0 = colorDistanceSq(px.r, px.g, px.b, c0.r, c0.g, c0.b);
                        const d1 = colorDistanceSq(px.r, px.g, px.b, c1.r, c1.g, c1.b);
                        totalErr += d0 < d1 ? d0 : d1;
                    }

                    if (totalErr < bestErr) {
                        bestErr = totalErr;
                        bg = Math.min(unique[i], unique[j]);
                        fg = Math.max(unique[i], unique[j]);
                    }
                }
            }
        }

        const cBg = palette[bg];
        const cFg = palette[fg];
        const quantizedIndices = new Uint8Array(8);
        let pattern = 0;

        for (let x = 0; x < 8; x++) {
            const px = palette[indices[x]];
            const dBg = colorDistanceSq(px.r, px.g, px.b, cBg.r, cBg.g, cBg.b);
            const dFg = colorDistanceSq(px.r, px.g, px.b, cFg.r, cFg.g, cFg.b);

            if (dFg < dBg) {
                pattern |= (1 << (7 - x));
                quantizedIndices[x] = fg;
            } else {
                quantizedIndices[x] = bg;
            }
        }

        return {
            pattern,
            fg,
            bg,
            colorByte: ((fg << 4) | bg) & 0xff,
            hasClash,
            quantizedIndices
        };
    }

    // Quantizes an 8x1 RGBA sliver (length 32) to MSX SCREEN 2 constraints (15 fixed colors)
    function quantizeSliver8x1(rowRgba, palette = PALETTE_QUANTIZE) {
        const nearest = new Uint8Array(8);
        const uniqueSet = new Set();

        for (let x = 0; x < 8; x++) {
            const off = x * 4;
            const a = rowRgba[off + 3];
            const idx = a < 128 ? 1 : nearestColorIndex(rowRgba[off], rowRgba[off + 1], rowRgba[off + 2], false, palette);
            nearest[x] = idx;
            uniqueSet.add(idx);
        }

        const unique = Array.from(uniqueSet);
        let bg = 1;
        let fg = 1;
        let hasClash = false;

        if (unique.length === 1) {
            bg = unique[0];
            fg = unique[0];
            return {
                pattern: 0x00,
                fg,
                bg,
                colorByte: ((fg << 4) | bg) & 0xff,
                hasClash: false,
                quantizedIndices: nearest
            };
        }

        if (unique.length === 2) {
            bg = Math.min(unique[0], unique[1]);
            fg = Math.max(unique[0], unique[1]);
        } else {
            hasClash = true;
            let bestErr = Infinity;

            for (let i = 0; i < unique.length; i++) {
                for (let j = i + 1; j < unique.length; j++) {
                    const c0 = palette[unique[i]];
                    const c1 = palette[unique[j]];
                    let totalErr = 0;

                    for (let x = 0; x < 8; x++) {
                        const off = x * 4;
                        const d0 = colorDistanceSq(rowRgba[off], rowRgba[off + 1], rowRgba[off + 2], c0.r, c0.g, c0.b);
                        const d1 = colorDistanceSq(rowRgba[off], rowRgba[off + 1], rowRgba[off + 2], c1.r, c1.g, c1.b);
                        totalErr += d0 < d1 ? d0 : d1;
                    }

                    if (totalErr < bestErr) {
                        bestErr = totalErr;
                        bg = Math.min(unique[i], unique[j]);
                        fg = Math.max(unique[i], unique[j]);
                    }
                }
            }
        }

        const cBg = palette[bg];
        const cFg = palette[fg];
        const quantizedIndices = new Uint8Array(8);
        let pattern = 0;

        for (let x = 0; x < 8; x++) {
            const off = x * 4;
            const dBg = colorDistanceSq(rowRgba[off], rowRgba[off + 1], rowRgba[off + 2], cBg.r, cBg.g, cBg.b);
            const dFg = colorDistanceSq(rowRgba[off], rowRgba[off + 1], rowRgba[off + 2], cFg.r, cFg.g, cFg.b);

            if (dFg < dBg) {
                pattern |= (1 << (7 - x));
                quantizedIndices[x] = fg;
            } else {
                quantizedIndices[x] = bg;
            }
        }

        return {
            pattern,
            fg,
            bg,
            colorByte: ((fg << 4) | bg) & 0xff,
            hasClash,
            quantizedIndices
        };
    }

    MSXGfx.Palette = {
        MSX1: PALETTE_MSX1,
        MSX2: PALETTE_MSX2,
        QUANTIZE: PALETTE_QUANTIZE,
        PALETTES,
        getPalette,
        colorDistanceSq,
        nearestColorIndex,
        quantizeSliver8x1,
        quantizeSliver8x1FromIndices
    };
})();
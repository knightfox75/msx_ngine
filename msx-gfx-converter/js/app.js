(() => {
    "use strict";

    const MSXGfx = (window.MSXGfx = window.MSXGfx || {});

    const dom = {
        fileInput: document.getElementById("fileInput"),
        asmImportInput: document.getElementById("asmImportInput"),
        dropZone: document.getElementById("dropZone"),
        fileNameLabel: document.getElementById("fileNameLabel"),
        assetType: document.getElementById("assetType"),
        palettePreset: document.getElementById("palettePreset"),
        labelPrefix: document.getElementById("labelPrefix"),
        bgControls: document.getElementById("bgControls"),
        chkDedupTiles: document.getElementById("chkDedupTiles"),
        chkClashOverlay: document.getElementById("chkClashOverlay"),
        clashSummary: document.getElementById("clashSummary"),
        spriteControls: document.getElementById("spriteControls"),
        spriteLayout: document.getElementById("spriteLayout"),
        spriteTransMode: document.getElementById("spriteTransMode"),
        zoomButtons: Array.from(document.querySelectorAll(".zoom-btn")),
        statRaw: document.getElementById("statRaw"),
        statSourceAsm: document.getElementById("statSourceAsm"),
        statZx0: document.getElementById("statZx0"),
        statSavings: document.getElementById("statSavings"),
        statVerify: document.getElementById("statVerify"),
        sourceDims: document.getElementById("sourceDims"),
        canvasSource: document.getElementById("canvasSource"),
        canvasPreview: document.getElementById("canvasPreview"),
        canvasOverlay: document.getElementById("canvasOverlay"),
        btnDownloadPng: document.getElementById("btnDownloadPng"),
        btnCopyAsm: document.getElementById("btnCopyAsm"),
        btnDownloadAsm: document.getElementById("btnDownloadAsm"),
        asmOutput: document.getElementById("asmOutput")
    };

    const state = {
        sourceImageData: null,
        sourceIndexedPixels: null,
        sourceFormatNote: "",
        sourceAsmBytes: null,
        lastResult: null,
        zoom: 1
    };

    function derivePrefixFromFilename(name) {
        const base = name.replace(/\.[^.]+$/, "");
        const clean = base
            .toUpperCase()
            .replace(/[^A-Z0-9_]/g, "_")
            .replace(/_+/g, "_")
            .replace(/^_+|_+$/g, "");
        return clean || "ASSET";
    }

    function updateModeVisibility() {
        const isBg = dom.assetType.value === "bg_scr2";
        dom.bgControls.classList.toggle("hidden", !isBg);
        dom.spriteControls.classList.toggle("hidden", isBg);
    }

    function applyZoom() {
        const canvases = [dom.canvasSource, dom.canvasPreview, dom.canvasOverlay];
        for (const cv of canvases) {
            cv.style.width = `${cv.width * state.zoom}px`;
            cv.style.height = `${cv.height * state.zoom}px`;
        }
    }

    function extractScreen2ImageData(sourceData) {
        if (sourceData.width === 256 && sourceData.height === 192) {
            return sourceData;
        }
        const off = document.createElement("canvas");
        off.width = 256;
        off.height = 192;
        const octx = off.getContext("2d");
        octx.fillStyle = "#000000";
        octx.fillRect(0, 0, 256, 192);

        const tmp = document.createElement("canvas");
        tmp.width = sourceData.width;
        tmp.height = sourceData.height;
        tmp.getContext("2d").putImageData(sourceData, 0, 0);

        octx.imageSmoothingEnabled = false;
        octx.drawImage(tmp, 0, 0);
        return octx.getImageData(0, 0, 256, 192);
    }

    function drawClashOverlay(result) {
        const octx = dom.canvasOverlay.getContext("2d");
        octx.clearRect(0, 0, dom.canvasOverlay.width, dom.canvasOverlay.height);

        if (result.mode !== "bg_scr2") return;

        const count = result.clashSlivers.length;
        dom.clashSummary.textContent = `Clash rows: ${count}`;
        dom.clashSummary.classList.toggle("warn", count > 0);

        if (!dom.chkClashOverlay.checked || count === 0) return;

        octx.fillStyle = "rgba(242, 95, 92, 0.55)";
        for (const s of result.clashSlivers) {
            octx.fillRect(s.x, s.y, 8, 1);
        }
    }

    function updateStats(result) {
        dom.statRaw.textContent = `${result.rawTotal} B`;
        dom.statSourceAsm.textContent = state.sourceAsmBytes !== null ? `${state.sourceAsmBytes} B` : "N/A";
        dom.statZx0.textContent = `${result.outTotal} B`;

        const base = state.sourceAsmBytes !== null ? state.sourceAsmBytes : result.rawTotal;
        if (base > 0) {
            const pct = (((base - result.outTotal) / base) * 100).toFixed(1);
            const refLabel = state.sourceAsmBytes !== null ? "vs ASM" : "vs Raw";
            dom.statSavings.textContent = `${pct}% (${refLabel})`;
        } else {
            dom.statSavings.textContent = "-";
        }

        dom.statVerify.textContent = result.verified ? "PASS (Bit-Exact)" : "FAIL";
        dom.statVerify.className = result.verified ? "stat-ok" : "stat-err";
    }

    function runConversion() {
        if (!state.sourceImageData) return;

        const mode = dom.assetType.value;
        const labelPrefix = dom.labelPrefix.value;
        const palettePreset = dom.palettePreset.value;

        let result;
        if (mode === "bg_scr2") {
            const scr2Data = extractScreen2ImageData(state.sourceImageData);
            const exactScr2Indices =
                state.sourceImageData.width === 256 && state.sourceImageData.height === 192
                    ? state.sourceIndexedPixels
                    : null;
            result = MSXGfx.Converter.convertScreen2(scr2Data, {
                palettePreset,
                indexedPixels: exactScr2Indices,
                dedupTiles: dom.chkDedupTiles.checked,
                labelPrefix
            });
        } else {
            result = MSXGfx.Converter.convertSprites(state.sourceImageData, {
                size: mode === "spr_8x8" ? 8 : 16,
                layout: dom.spriteLayout.value,
                transMode: dom.spriteTransMode.value,
                indexedPixels: state.sourceIndexedPixels,
                labelPrefix
            });
        }

        state.lastResult = result;

        dom.canvasPreview.width = result.previewWidth;
        dom.canvasPreview.height = result.previewHeight;
        dom.canvasOverlay.width = result.previewWidth;
        dom.canvasOverlay.height = result.previewHeight;

        const pctx = dom.canvasPreview.getContext("2d");
        pctx.putImageData(new ImageData(result.previewRgba, result.previewWidth, result.previewHeight), 0, 0);

        drawClashOverlay(result);
        applyZoom();
        updateStats(result);

        dom.asmOutput.value = result.asmText;
        dom.btnCopyAsm.disabled = false;
        dom.btnDownloadAsm.disabled = false;
        dom.btnDownloadPng.disabled = false;
    }

    function setSourceImageData(imgData, fileName, autoSelectMode) {
        state.sourceImageData = imgData;
        dom.canvasSource.width = imgData.width;
        dom.canvasSource.height = imgData.height;
        dom.canvasSource.getContext("2d").putImageData(imgData, 0, 0);
        const note = state.sourceFormatNote ? ` · ${state.sourceFormatNote}` : "";
        dom.sourceDims.textContent = `${imgData.width}x${imgData.height} px${note}`;
        dom.fileNameLabel.textContent = fileName;

        if (autoSelectMode) {
            if (imgData.width === 256 && imgData.height === 192) {
                dom.assetType.value = "bg_scr2";
            } else if (imgData.width % 16 === 0 && imgData.height % 16 === 0 && imgData.width <= 128) {
                dom.assetType.value = "spr_16x16";
            }
            updateModeVisibility();
        }

        runConversion();
    }

    async function loadImageFile(file) {
        let parsedBmp = null;
        if (file.name.toLowerCase().endsWith(".bmp")) {
            try {
                const buf = await file.arrayBuffer();
                parsedBmp = MSXGfx.Converter.parseIndexedBmp(buf);
            } catch (_err) {
                parsedBmp = null;
            }
        }

        const url = URL.createObjectURL(file);
        const img = new Image();
        img.onload = () => {
            URL.revokeObjectURL(url);
            const off = document.createElement("canvas");
            off.width = img.width;
            off.height = img.height;
            const ctx = off.getContext("2d");
            ctx.drawImage(img, 0, 0);
            const imgData = ctx.getImageData(0, 0, img.width, img.height);

            state.sourceAsmBytes = null;
            state.sourceIndexedPixels = parsedBmp ? parsedBmp.msxIndices : null;
            state.sourceFormatNote = parsedBmp ? parsedBmp.mappingMode : "RGB Quantized";
            dom.labelPrefix.value = derivePrefixFromFilename(file.name);
            setSourceImageData(imgData, file.name, true);
        };
        img.onerror = () => {
            URL.revokeObjectURL(url);
            alert(`Could not load image: ${file.name}`);
        };
        img.src = url;
    }

    function loadAsmFile(file) {
        const reader = new FileReader();
        reader.onload = () => {
            try {
                const imported = MSXGfx.Converter.importAsm(String(reader.result), dom.palettePreset.value);
                state.sourceAsmBytes = imported.sourceBytes;
                state.sourceIndexedPixels = imported.indexedPixels || null;
                state.sourceFormatNote = imported.formatNote || "ASM Exact Indices";
                dom.assetType.value = imported.assetType;
                dom.labelPrefix.value = imported.labelPrefix;
                if (imported.assetType !== "bg_scr2") {
                    dom.spriteLayout.value = "vertical";
                    dom.spriteTransMode.value = "auto";
                }
                updateModeVisibility();
                setSourceImageData(imported.imageData, `${file.name} (imported)`, false);
            } catch (err) {
                alert(err.message);
            }
        };
        reader.readAsText(file);
    }

    function handleDroppedOrSelectedFile(file) {
        if (!file) return;
        const lower = file.name.toLowerCase();
        if (lower.endsWith(".asm") || lower.endsWith(".txt")) {
            loadAsmFile(file);
        } else {
            loadImageFile(file);
        }
    }

    function bindEvents() {
        dom.fileInput.addEventListener("change", (e) => {
            const file = e.target.files[0];
            if (file) loadImageFile(file);
            e.target.value = "";
        });

        dom.asmImportInput.addEventListener("change", (e) => {
            const file = e.target.files[0];
            if (file) loadAsmFile(file);
            e.target.value = "";
        });

        dom.dropZone.addEventListener("click", () => dom.fileInput.click());

        dom.dropZone.addEventListener("dragover", (e) => {
            e.preventDefault();
            dom.dropZone.classList.add("dragover");
        });

        dom.dropZone.addEventListener("dragleave", () => {
            dom.dropZone.classList.remove("dragover");
        });

        dom.dropZone.addEventListener("drop", (e) => {
            e.preventDefault();
            dom.dropZone.classList.remove("dragover");
            const file = e.dataTransfer.files[0];
            handleDroppedOrSelectedFile(file);
        });

        dom.assetType.addEventListener("change", () => {
            updateModeVisibility();
            runConversion();
        });

        [
            dom.palettePreset,
            dom.labelPrefix,
            dom.chkDedupTiles,
            dom.spriteLayout,
            dom.spriteTransMode
        ].forEach((el) => el.addEventListener("change", runConversion));

        dom.chkClashOverlay.addEventListener("change", () => {
            if (state.lastResult) drawClashOverlay(state.lastResult);
        });

        dom.zoomButtons.forEach((btn) => {
            btn.addEventListener("click", () => {
                state.zoom = Number(btn.dataset.zoom) || 1;
                dom.zoomButtons.forEach((b) => b.classList.toggle("active", b === btn));
                applyZoom();
            });
        });

        dom.btnCopyAsm.addEventListener("click", async () => {
            const text = dom.asmOutput.value;
            if (!text) return;
            try {
                await navigator.clipboard.writeText(text);
            } catch (_err) {
                dom.asmOutput.select();
                document.execCommand("copy");
            }
            const old = dom.btnCopyAsm.textContent;
            dom.btnCopyAsm.textContent = "Copied!";
            setTimeout(() => {
                dom.btnCopyAsm.textContent = old;
            }, 1200);
        });

        dom.btnDownloadAsm.addEventListener("click", () => {
            const text = dom.asmOutput.value;
            if (!text) return;
            const blob = new Blob([text], { type: "text/plain;charset=utf-8" });
            const url = URL.createObjectURL(blob);
            const a = document.createElement("a");
            a.href = url;
            a.download = `${(dom.labelPrefix.value || "asset").toLowerCase()}.asm`;
            a.click();
            URL.revokeObjectURL(url);
        });

        dom.btnDownloadPng.addEventListener("click", () => {
            dom.canvasPreview.toBlob((blob) => {
                if (!blob) return;
                const url = URL.createObjectURL(blob);
                const a = document.createElement("a");
                a.href = url;
                a.download = `${(dom.labelPrefix.value || "asset").toLowerCase()}_msx.png`;
                a.click();
                URL.revokeObjectURL(url);
            }, "image/png");
        });
    }

    updateModeVisibility();
    bindEvents();
})();
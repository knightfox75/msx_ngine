/* *****************************************************************************
 *
 *  N'gine for MSX (Z80 Assembly) — Documentation Interactivity & Z80 Renderer
 *  Version 1.0.2
 *
 *  (C) 2027 Cesar Rincon "NightFox" | https://nightfoxandco.com
 *  Licensed under the MIT License
 *
 * ****************************************************************************/

(() => {
    "use strict";

    const STORAGE_KEY = "ngn_docs_lang";

    const state = {
        lang: "en",
        activeModule: "all",
        searchQuery: ""
    };

    const dom = {
        langButtons: Array.from(document.querySelectorAll(".lang-btn")),
        mobileMenuBtn: document.getElementById("mobileMenuBtn"),
        mainNav: document.getElementById("mainNav"),
        navLinks: Array.from(document.querySelectorAll("#mainNav a")),
        viewerTabs: Array.from(document.querySelectorAll(".viewer-tab")),
        memPanels: Array.from(document.querySelectorAll(".mem-panel")),
        apiSearch: document.getElementById("apiSearch"),
        apiSearchClear: document.getElementById("apiSearchClear"),
        apiResultCount: document.getElementById("apiResultCount"),
        apiFilterBar: document.getElementById("apiFilterBar"),
        filterChips: Array.from(document.querySelectorAll(".filter-chip")),
        apiCatalog: document.getElementById("apiCatalog"),
        apiEmptyState: document.getElementById("apiEmptyState"),
        hidMatrixToggle: document.getElementById("hidMatrixToggle"),
        hidMatrixBody: document.getElementById("hidMatrixBody"),
        hidKeyRows: document.getElementById("hidKeyRows"),
        hidJoyList: document.getElementById("hidJoyList")
    };

    /* ---------------------------------------------------------------------- */
    /* Utilities                                                              */
    /* ---------------------------------------------------------------------- */

    function escapeHtml(str) {
        return String(str)
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
            .replace(/"/g, "&quot;");
    }

    function getNestedValue(obj, path) {
        return path.split(".").reduce((acc, part) => (acc && acc[part] !== undefined ? acc[part] : null), obj);
    }

    function detectInitialLanguage() {
        try {
            const saved = localStorage.getItem(STORAGE_KEY);
            if (saved === "en" || saved === "es") return saved;
        } catch (_err) {
            // Ignore storage access errors in restricted contexts
        }
        const browserLang = (navigator.language || "en").toLowerCase();
        return browserLang.startsWith("es") ? "es" : "en";
    }

    function saveLanguage(lang) {
        try {
            localStorage.setItem(STORAGE_KEY, lang);
        } catch (_err) {
            // Ignore storage access errors
        }
    }

    /* ---------------------------------------------------------------------- */
    /* Lightweight Z80 / asMSX Syntax Highlighter                             */
    /* ---------------------------------------------------------------------- */

    const Z80_TOKEN_RE = /("[^"]*")|(^\s*(?:@@?[A-Za-z0-9_]+|[A-Za-z_][A-Za-z0-9_]*):)|(\.[A-Za-z_][A-Za-z0-9_]*\b)|(\$[0-9A-Fa-f]+\b)|(\b(?:ld|ldir|lddr|call|jp|jr|ret|reti|retn|rst|push|pop|ex|exx|add|adc|sub|sbc|inc|dec|and|or|xor|cp|cpd|cpi|cpl|daa|di|ei|halt|nop|bit|set|res|sla|sra|srl|rl|rlc|rlca|rla|rr|rrc|rrca|rra|djnz|scf|ccf|in|out|db|dw|ds|equ)\b)|(\b(?:af|bc|de|hl|ix|iy|sp|nz|nc|po|pe|a|b|c|d|e|h|l|r|z)\b)/gi;

    function splitAsmComment(line) {
        let inQuotes = false;
        for (let i = 0; i < line.length; i++) {
            const ch = line[i];
            if (ch === '"') {
                inQuotes = !inQuotes;
            } else if (ch === ";" && !inQuotes) {
                return { code: line.slice(0, i), comment: line.slice(i) };
            }
        }
        return { code: line, comment: "" };
    }

    function highlightAsmLine(line) {
        const { code, comment } = splitAsmComment(line);
        let out = "";
        let lastIdx = 0;

        Z80_TOKEN_RE.lastIndex = 0;
        let match;
        while ((match = Z80_TOKEN_RE.exec(code)) !== null) {
            if (match.index > lastIdx) {
                out += escapeHtml(code.slice(lastIdx, match.index));
            }
            const full = match[0];
            if (match[1]) {
                out += `<span class="z80-str">${escapeHtml(full)}</span>`;
            } else if (match[2]) {
                out += `<span class="z80-lbl">${escapeHtml(full)}</span>`;
            } else if (match[3]) {
                out += `<span class="z80-dir">${escapeHtml(full)}</span>`;
            } else if (match[4]) {
                out += `<span class="z80-hex">${escapeHtml(full)}</span>`;
            } else if (match[5]) {
                out += `<span class="z80-op">${escapeHtml(full)}</span>`;
            } else if (match[6]) {
                out += `<span class="z80-reg">${escapeHtml(full)}</span>`;
            }
            lastIdx = Z80_TOKEN_RE.lastIndex;
        }

        if (lastIdx < code.length) {
            out += escapeHtml(code.slice(lastIdx));
        }
        if (comment) {
            out += `<span class="z80-cmt">${escapeHtml(comment)}</span>`;
        }
        return out;
    }

    function highlightZ80Source(rawText) {
        return String(rawText)
            .split("\n")
            .map(highlightAsmLine)
            .join("\n");
    }

    function highlightStaticCodeBlocks() {
        const staticBlocks = document.querySelectorAll(".code-asm code");
        staticBlocks.forEach((codeEl) => {
            if (codeEl.dataset.highlighted === "1") return;
            codeEl.innerHTML = highlightZ80Source(codeEl.textContent);
            codeEl.dataset.highlighted = "1";
        });
    }

    /* ---------------------------------------------------------------------- */
    /* Clipboard Copy Handling                                                */
    /* ---------------------------------------------------------------------- */

    async function copyTextToClipboard(text, btn) {
        const dict = window.NGN_I18N[state.lang].ui;
        try {
            if (navigator.clipboard && navigator.clipboard.writeText) {
                await navigator.clipboard.writeText(text);
            } else {
                const tmp = document.createElement("textarea");
                tmp.value = text;
                tmp.style.position = "fixed";
                tmp.style.opacity = "0";
                document.body.appendChild(tmp);
                tmp.select();
                document.execCommand("copy");
                document.body.removeChild(tmp);
            }
        } catch (_err) {
            return;
        }

        btn.textContent = dict.copied;
        btn.classList.add("copied");
        window.setTimeout(() => {
            btn.textContent = window.NGN_I18N[state.lang].ui.copy;
            btn.classList.remove("copied");
        }, 1200);
    }

    /* ---------------------------------------------------------------------- */
    /* API Reference Rendering & Filtering                                    */
    /* ---------------------------------------------------------------------- */

    function renderApiCatalog() {
        const routines = window.NGN_API_ROUTINES || [];
        const dict = window.NGN_I18N[state.lang];
        const query = state.searchQuery.trim().toLowerCase();

        const filtered = routines.filter((item) => {
            if (state.activeModule !== "all" && item.module !== state.activeModule) {
                return false;
            }
            if (!query) return true;

            const haystack = [
                item.name,
                item.file,
                item.badge,
                dict.modules[item.module] || item.module,
                item.desc[state.lang],
                item.input[state.lang],
                item.output[state.lang],
                item.modifies.join(" "),
                item.note ? item.note[state.lang] : "",
                item.code
            ]
                .join(" ")
                .toLowerCase();

            return haystack.includes(query);
        });

        const unit = filtered.length === 1 ? dict.ui.routinesSingular : dict.ui.routinesPlural;
        dom.apiResultCount.textContent = `${filtered.length} ${unit}`;
        dom.apiEmptyState.hidden = filtered.length > 0;

        if (filtered.length === 0) {
            dom.apiCatalog.innerHTML = "";
            return;
        }

        const html = filtered
            .map((item) => {
                const modLabel = dict.modules[item.module] || item.module;
                const regBadges = item.modifies
                    .map((reg) => {
                        const isNone = reg.toLowerCase().startsWith("none");
                        return `<span class="reg-badge${isNone ? " reg-none" : ""}">${escapeHtml(reg)}</span>`;
                    })
                    .join("");

                const noteHtml = item.note
                    ? `<p class="api-note"><strong>${escapeHtml(dict.ui.notePrefix)}</strong> ${escapeHtml(item.note[state.lang])}</p>`
                    : "";

                const codeId = `apiCode-${item.id}`;

                return `
                <article class="api-card" data-module="${escapeHtml(item.module)}">
                    <div class="api-card-head">
                        <div class="api-badges">
                            <span class="api-mod-badge">${escapeHtml(modLabel)}</span>
                            <span class="api-flag-badge">${escapeHtml(item.file)}</span>
                            <span class="api-flag-badge">${escapeHtml(item.badge)}</span>
                        </div>
                        <h3 class="api-title">${escapeHtml(item.name)}</h3>
                    </div>

                    <p class="api-desc">${escapeHtml(item.desc[state.lang])}</p>

                    <div class="abi-grid">
                        <div class="abi-row">
                            <span class="abi-label abi-in">${escapeHtml(dict.ui.abiIn)}</span>
                            <span class="abi-val">${escapeHtml(item.input[state.lang])}</span>
                        </div>
                        <div class="abi-row">
                            <span class="abi-label abi-out">${escapeHtml(dict.ui.abiOut)}</span>
                            <span class="abi-val">${escapeHtml(item.output[state.lang])}</span>
                        </div>
                        <div class="abi-row">
                            <span class="abi-label abi-mod">${escapeHtml(dict.ui.abiMod)}</span>
                            <span class="abi-val">${regBadges}</span>
                        </div>
                    </div>

                    ${noteHtml}

                    <div class="code-box">
                        <div class="code-box-head">
                            <span>${escapeHtml(dict.ui.exampleTitle)}</span>
                            <button type="button" class="copy-btn" data-copy-target="${escapeHtml(codeId)}">${escapeHtml(dict.ui.copy)}</button>
                        </div>
                        <pre id="${escapeHtml(codeId)}" class="code-asm"><code>${highlightZ80Source(item.code)}</code></pre>
                    </div>
                </article>`;
            })
            .join("");

        dom.apiCatalog.innerHTML = html;
    }

    /* ---------------------------------------------------------------------- */
    /* HID Matrix Reference Rendering                                         */
    /* ---------------------------------------------------------------------- */

    function renderHidMatrix() {
        const hid = window.NGN_HID_MAP;
        const dict = window.NGN_I18N[state.lang];
        if (!hid) return;

        dom.hidKeyRows.innerHTML = hid.rows
            .map((entry) => {
                const rowTitle = typeof entry.row === "number"
                    ? `${dict.ui.rowPrefix} ${entry.row}`
                    : entry.row;

                const chips = entry.keys
                    .map((keyName) => `<span class="key-chip">${escapeHtml(keyName)}</span>`)
                    .join("");

                return `
                <div class="matrix-row-card">
                    <div class="matrix-row-title">${escapeHtml(rowTitle)}</div>
                    <div class="key-chip-list">${chips}</div>
                </div>`;
            })
            .join("");

        dom.hidJoyList.innerHTML = hid.joysticks
            .map((joyName) => `<span class="joy-chip">${escapeHtml(joyName)}</span>`)
            .join("");
    }

    /* ---------------------------------------------------------------------- */
    /* Internationalization (EN / ES)                                         */
    /* ---------------------------------------------------------------------- */

    function applyLanguage(lang) {
        if (!window.NGN_I18N || !window.NGN_I18N[lang]) return;
        state.lang = lang;
        saveLanguage(lang);

        document.documentElement.lang = lang;
        dom.langButtons.forEach((btn) => {
            btn.classList.toggle("active", btn.dataset.lang === lang);
        });

        const dict = window.NGN_I18N[lang];

        document.querySelectorAll("[data-i18n]").forEach((el) => {
            const val = getNestedValue(dict, el.dataset.i18n);
            if (typeof val === "string") {
                if (val.includes("<")) {
                    el.innerHTML = val;
                } else {
                    el.textContent = val;
                }
            }
        });

        document.querySelectorAll("[data-i18n-placeholder]").forEach((el) => {
            const val = getNestedValue(dict, el.dataset.i18nPlaceholder);
            if (typeof val === "string") {
                el.placeholder = val;
            }
        });

        dom.filterChips.forEach((chip) => {
            const mod = chip.dataset.module;
            if (dict.modules[mod]) {
                chip.textContent = dict.modules[mod];
            }
        });

        // Update HID accordion toggle label matching current state
        const isExpanded = dom.hidMatrixToggle.getAttribute("aria-expanded") === "true";
        const toggleLabel = dom.hidMatrixToggle.querySelector("[data-i18n]");
        if (toggleLabel) {
            toggleLabel.textContent = isExpanded ? dict.ui.matrixHide : dict.ui.matrixShow;
        }

        // Reset non-copied button labels
        document.querySelectorAll(".copy-btn:not(.copied)").forEach((btn) => {
            btn.textContent = dict.ui.copy;
        });

        renderHidMatrix();
        renderApiCatalog();
    }

    /* ---------------------------------------------------------------------- */
    /* Event Bindings                                                         */
    /* ---------------------------------------------------------------------- */

    function bindEvents() {
        // Language switcher
        dom.langButtons.forEach((btn) => {
            btn.addEventListener("click", () => {
                const targetLang = btn.dataset.lang;
                if (targetLang && targetLang !== state.lang) {
                    applyLanguage(targetLang);
                }
            });
        });

        // Mobile navigation drawer
        dom.mobileMenuBtn.addEventListener("click", () => {
            const isOpen = dom.mainNav.classList.toggle("open");
            dom.mobileMenuBtn.setAttribute("aria-expanded", String(isOpen));
        });

        dom.navLinks.forEach((link) => {
            link.addEventListener("click", () => {
                if (dom.mainNav.classList.contains("open")) {
                    dom.mainNav.classList.remove("open");
                    dom.mobileMenuBtn.setAttribute("aria-expanded", "false");
                }
            });
        });

        // Interactive memory architecture tabs
        dom.viewerTabs.forEach((tabBtn) => {
            tabBtn.addEventListener("click", () => {
                const targetId = `memTab-${tabBtn.dataset.memTab}`;
                dom.viewerTabs.forEach((btn) => {
                    const active = btn === tabBtn;
                    btn.classList.toggle("active", active);
                    btn.setAttribute("aria-selected", String(active));
                });
                dom.memPanels.forEach((panel) => {
                    const active = panel.id === targetId;
                    panel.classList.toggle("active", active);
                    panel.hidden = !active;
                });
            });
        });

        // API search & module filter chips
        dom.apiSearch.addEventListener("input", (e) => {
            state.searchQuery = e.target.value;
            dom.apiSearchClear.hidden = state.searchQuery.length === 0;
            renderApiCatalog();
        });

        dom.apiSearchClear.addEventListener("click", () => {
            state.searchQuery = "";
            dom.apiSearch.value = "";
            dom.apiSearchClear.hidden = true;
            renderApiCatalog();
            dom.apiSearch.focus();
        });

        dom.apiFilterBar.addEventListener("click", (e) => {
            const chip = e.target.closest(".filter-chip");
            if (!chip) return;
            state.activeModule = chip.dataset.module || "all";
            dom.filterChips.forEach((btn) => btn.classList.toggle("active", btn === chip));
            renderApiCatalog();
        });

        // Keyboard shortcut '/' to focus API search, Escape to clear
        document.addEventListener("keydown", (e) => {
            const tag = document.activeElement ? document.activeElement.tagName : "";
            const isTyping = tag === "INPUT" || tag === "TEXTAREA" || tag === "SELECT";

            if (e.key === "/" && !isTyping) {
                e.preventDefault();
                dom.apiSearch.focus();
            } else if (e.key === "Escape" && document.activeElement === dom.apiSearch && state.searchQuery) {
                state.searchQuery = "";
                dom.apiSearch.value = "";
                dom.apiSearchClear.hidden = true;
                renderApiCatalog();
            }
        });

        // Delegated Copy-to-Clipboard for all static and dynamic code boxes
        document.addEventListener("click", (e) => {
            const btn = e.target.closest(".copy-btn");
            if (!btn) return;
            const targetId = btn.dataset.copyTarget;
            const targetEl = targetId ? document.getElementById(targetId) : null;
            if (!targetEl) return;
            copyTextToClipboard(targetEl.textContent, btn);
        });

        // HID Matrix accordion
        dom.hidMatrixToggle.addEventListener("click", () => {
            const expanded = dom.hidMatrixToggle.getAttribute("aria-expanded") === "true";
            const nextState = !expanded;
            dom.hidMatrixToggle.setAttribute("aria-expanded", String(nextState));
            dom.hidMatrixBody.hidden = !nextState;

            const icon = dom.hidMatrixToggle.querySelector(".accordion-icon");
            if (icon) icon.textContent = nextState ? "−" : "+";

            const label = dom.hidMatrixToggle.querySelector("[data-i18n]");
            const dict = window.NGN_I18N[state.lang];
            if (label && dict) {
                label.textContent = nextState ? dict.ui.matrixHide : dict.ui.matrixShow;
            }
        });

        // Scrollspy for navigation links
        if ("IntersectionObserver" in window) {
            const sections = dom.navLinks
                .map((link) => document.querySelector(link.getAttribute("href")))
                .filter(Boolean);

            const observer = new IntersectionObserver(
                (entries) => {
                    entries.forEach((entry) => {
                        if (!entry.isIntersecting) return;
                        const activeId = `#${entry.target.id}`;
                        dom.navLinks.forEach((link) => {
                            link.classList.toggle("active", link.getAttribute("href") === activeId);
                        });
                    });
                },
                { rootMargin: "-30% 0px -60% 0px", threshold: 0 }
            );

            sections.forEach((sec) => observer.observe(sec));
        }
    }

    /* ---------------------------------------------------------------------- */
    /* Boot                                                                   */
    /* ---------------------------------------------------------------------- */

    highlightStaticCodeBlocks();
    bindEvents();
    applyLanguage(detectInitialLanguage());
})();
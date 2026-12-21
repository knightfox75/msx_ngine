/* *****************************************************************************
 *
 *  N'gine for MSX (Z80 Assembly) — Bilingual UI Dictionary (EN / ES)
 *  Version 1.0.0
 *
 *  (C) 2027 Cesar Rincon "NightFox" | https://nightfoxandco.com
 *  Licensed under the MIT License
 *
 * ****************************************************************************/

(() => {
    "use strict";

    window.NGN_I18N = {
        en: {
            nav: {
                quickStart: "Quick Start",
                assetPipeline: "GFX Converter",
                api: "API Reference",
                hid: "HID Matrix",
                hardware: "Hardware Notes"
            },
            hero: {
                title: "Low-level Z80 runtime library for MSX homebrew.",
                lead: "N'gine for MSX provides deterministic VSYNC synchronization, atomic row-based keyboard scanning, PSG/joystick I/O, hardware sprite shadow management, ZX0 asset decompression, and clean multi-target builds (.ROM, .BIN, .CAS/.WAV).",
                ctaApi: "Explore API Reference ↓",
                ctaQuick: "Quick Start",
                ctaGithub: "Repository",
                specCompatLabel: "Compatibility",
                specRamLabel: "RAM Footprint",
                specTargetsLabel: "Build Targets"
            },
            viewer: {
                title: "Memory & VRAM Architecture",
                rom: {
                    p0: "System calls (.BIOS), VDP/PSG/Slot routines",
                    p1: "16B MSX header + 12B signature + H.STKE slot/stack bootstrap",
                    p2: "Mapped via ENASLT in PROGRAM_POST_BOOT (user code & ZX0 data)",
                    p3vars: "HID arrays, 32-sprite shadow, H.TIMI backup & 2KB NGN_RAM_BUFFER",
                    p3free: "SP relocated to HIMEM ($FC4A); safely below Disk-ROM work area"
                },
                bin: {
                    p0: "BIOS routines & BASIC interpreter",
                    p1: "Untouched system slots",
                    p2: "ngn_boot.asm, application code, N'gine runtime & assets",
                    p3vars: "Unified .ORG $C000 keeps variables clear of Disk-ROM HIMEM",
                    p3free: "Relocatable to $E380 in formats/f_binary.asm if Disk-ROM is absent"
                },
                vram: {
                    chr: "3 Pattern Generator banks (2048 bytes each)",
                    nam: "3 Name Table banks (32x8 tile indices = 256 bytes each)",
                    atr: "32 hardware sprite attributes (Y, X, Pattern, Color/EC)",
                    clr: "3 Color Table banks (2048 bytes each, FG/BG nibbles)",
                    tbl: "256 x 8x8 patterns or 64 x 16x16 patterns (TL/BL/TR/BR)"
                }
            },
            quick: {
                kicker: "PROJECT SETUP",
                title: "Quick Start & Build Targets",
                subtitle: "Modular layout designed for asMSX 1.2 or higher with unified Page 3 RAM allocation across cartridge and BASIC targets.",
                treeTitle: "Project Directory Layout",
                buildTitle: "Target Selection & Compilation",
                buildDesc: "Uncomment exactly one target file inside <code>msx_ngine_template.asm</code> and assemble with <code>asmsx</code>. Ensure <code>ngn_consts.asm</code> and <code>ngn_boot.asm</code> remain above user code so ROM bootstrap code always lands in Page 1 (<code>$4000&ndash;$7FFF</code>).",
                orgTitle: "Unified .ORG $C000 Strategy",
                orgDesc: "All format files default to <code>.ORG $C000</code> (<code>$C000&ndash;$C8F4</code>), keeping variables safely below <code>HIMEM</code> even when a Disk-ROM pushes <code>HIMEM</code> down to <code>$Dxxx&ndash;$E2xx</code>. Tape-only projects that need low Page 3 can relocate <code>.ORG</code> in <code>formats/*.asm</code>."
            },
            gfx: {
                kicker: "ASSET PIPELINE",
                title: "MSX GFX Converter (ZX0 / N'gine)",
                subtitle: "Companion browser tool tailored to generate bit-exact ZX0 streams compatible with NGN_BACKGROUND_CREATE_ZX0 and NGN_SPRITE_LOAD_DATA_ZX0.",
                bgTitle: "Backgrounds (256×192)",
                bgDesc: "Splits the 256×192 frame into 3 banks (8×32 tiles each), quantizes every 8×1 pixel sliver to 2 colors with real-time clash highlighting, deduplicates identical tiles per bank, and emits 9 sequential ZX0 streams: <code>CHR_0..2</code>, <code>CLR_0..2</code>, and <code>NAM_0..2</code>.",
                sprTitle: "8×8 & 16×16 Quadrants",
                sprDesc: "Extracts frames from vertical strips, horizontal strips, or grids with selectable transparency (Alpha, Black, Magenta, or Corner Auto). 16×16 sprites are automatically packed in MSX VDP quadrant order (<strong>TL → BL → TR → BR</strong>, 32 bytes/frame) and compressed with ZX0.",
                bmpTitle: "Indexed BMP & ZX0 Check",
                bmpDesc: "Supports uncompressed 4bpp/8bpp indexed BMP files (auto-detecting both standard MSX <code>1&ndash;15</code> and NightFox Photoshop <code>0&ndash;14 &rarr; 1&ndash;15</code> palettes), re-imports modern ZX0/Raw <code>.ASM</code> assets, and verifies every output stream bit-for-bit against a <code>dzx0_standard.asm</code> simulator.",
                exampleLabel: "Loading MSX GFX Converter Output in Z80"
            },
            api: {
                kicker: "REFERENCE MANUAL",
                title: "API Reference by Module",
                subtitle: "Exact calling conventions, register inputs/outputs, clobbered registers, hardware notes, and copy-ready Z80 snippets for N'gine v1.0.0.",
                searchPlaceholder: "Filter routines, registers, or keywords (press /)...",
                filterAll: "All Modules",
                empty: "No routines match your current search filter."
            },
            hid: {
                kicker: "INPUT SYSTEM",
                title: "HID State Machine & Key Constants",
                subtitle: "Both keyboard keys (NGN_KEY_*) and joystick directions/triggers (NGN_JOY*) share the same 4-bit edge-detection state machine.",
                stateTitle: "Bitmask & Constant Values",
                colConstant: "Constant",
                colBinary: "Binary",
                colHex: "Hex",
                colMeaning: "State Meaning",
                stateIdle: "Not pressed (idle)",
                statePressed: "Newly pressed on this frame (LAST | PRESS | HELD)",
                stateHeld: "Held down from previous frame (LAST | HELD)",
                stateReleased: "Newly released on this frame (UP)",
                masksNote: "Individual bitmasks: <code>NGN_KEY_STATE_HELD</code> (1), <code>NGN_KEY_STATE_PRESS</code> (2), <code>NGN_KEY_STATE_UP</code> (4), <code>NGN_KEY_STATE_LAST</code> (8).",
                usageTitle: "Reading Edge & Hold Events",
                matrixToggle: "Show Complete Key & Joystick Variable Map (89 Keys + 12 Joystick Inputs)",
                joyVarsTitle: "Joystick Variables (ngn_vars.asm)"
            },
            hw: {
                kicker: "HARDWARE & BEST PRACTICES",
                title: "Architecture Guarantees & Game Loop",
                subtitle: "Design decisions built into N'gine v1.0.0 to prevent common MSX hardware pitfalls.",
                vsyncTitle: "H.TIMI vs H.KEYI",
                vsyncDesc: "Reading VDP S#0 inside <code>H.KEYI</code> ($FD9A) clears the VSYNC flag and breaks <code>H.TIMI</code> / <code>JIFFY</code>. N'gine chains safely onto <code>H.TIMI</code> ($FD9F), preserving the prior 5-byte hook.",
                ldirvmTitle: "LDIRVM BC=0 Protection",
                ldirvmDesc: "BIOS <code>LDIRVM</code> treats <code>BC = 0</code> as 65,536 bytes. Both background and sprite ZX0 loaders explicitly skip <code>LDIRVM</code> when uncompressed size is zero.",
                psgTitle: "I/O Port Direction",
                psgDesc: "PSG Register 7 must keep Bit 7 = <code>1</code> (Port B output) and Bit 6 = <code>0</code> (Port A input). <code>NGN_PSG_INIT</code> enforces <code>$B8</code> to prevent hardware short-circuits.",
                ramTitle: "Page 3 & ROM Boot",
                ramDesc: "ROM startup uses <code>H.STKE</code> to relocate <code>SP</code> to <code>HIMEM</code> before mapping Page 2, keeping the stack away from <code>$C000&ndash;$C8F4</code> variables.",
                loopTitle: "Recommended Main Game Loop (SCREEN 2 + 16×16 Sprites)"
            },
            modules: {
                all: "All Modules",
                boot: "Boot & Start",
                system: "System & VSYNC",
                screen: "Screen",
                text: "Text & BCD",
                keyboard: "Keyboard",
                psg: "PSG & Joystick",
                background: "Backgrounds",
                sprite: "Sprites",
                math: "Math",
                zx0: "ZX0"
            },
            ui: {
                copy: "Copy",
                copied: "Copied!",
                routinesSingular: "routine",
                routinesPlural: "routines",
                abiIn: "INPUT",
                abiOut: "OUTPUT",
                abiMod: "MODIFIES",
                notePrefix: "Note:",
                exampleTitle: "Z80 Usage Example",
                matrixShow: "Show Complete Key & Joystick Variable Map (89 Keys + 12 Joystick Inputs)",
                matrixHide: "Hide Complete Key & Joystick Variable Map",
                rowPrefix: "Row"
            }
        },
        es: {
            nav: {
                quickStart: "Inicio Rápido",
                assetPipeline: "Conversor GFX",
                api: "Referencia API",
                hid: "Matriz HID",
                hardware: "Notas Hardware"
            },
            hero: {
                title: "Librería Z80 de bajo nivel para desarrollo homebrew en MSX.",
                lead: "N'gine para MSX ofrece sincronización VSYNC determinista, escaneo atómico del teclado por filas, E/S de PSG y joystick, gestión de sprites por buffer sombra, descompresión ZX0 y compilación limpia multi-formato (.ROM, .BIN, .CAS/.WAV).",
                ctaApi: "Explorar Referencia API ↓",
                ctaQuick: "Inicio Rápido",
                ctaGithub: "Repositorio",
                specCompatLabel: "Compatibilidad",
                specRamLabel: "Huella en RAM",
                specTargetsLabel: "Formatos"
            },
            viewer: {
                title: "Arquitectura de Memoria y VRAM",
                rom: {
                    p0: "Llamadas al sistema (.BIOS), rutinas de VDP/PSG/Slots",
                    p1: "Cabecera MSX 16B + firma 12B + arranque de slot/pila vía H.STKE",
                    p2: "Mapeada con ENASLT en PROGRAM_POST_BOOT (código de usuario y datos ZX0)",
                    p3vars: "Arrays HID, sombra de 32 sprites, backup de H.TIMI y NGN_RAM_BUFFER (2 KB)",
                    p3free: "SP reubicado en HIMEM ($FC4A); seguro bajo el área de Disk-ROM"
                },
                bin: {
                    p0: "Rutinas de BIOS e intérprete BASIC",
                    p1: "Slots del sistema intactos",
                    p2: "ngn_boot.asm, código de aplicación, runtime N'gine y assets",
                    p3vars: ".ORG $C000 unificado mantiene las variables fuera del HIMEM de Disk-ROM",
                    p3free: "Reubicable a $E380 en formats/f_binary.asm si no hay Disk-ROM"
                },
                vram: {
                    chr: "3 bancos de patrones (2048 bytes cada uno)",
                    nam: "3 bancos de mapa de nombres (32x8 índices = 256 bytes cada uno)",
                    atr: "32 atributos de sprites hardware (Y, X, Patrón, Color/EC)",
                    clr: "3 bancos de tabla de color (2048 bytes cada uno, nibbles FG/BG)",
                    tbl: "256 patrones de 8x8 o 64 patrones de 16x16 (TL/BL/TR/BR)"
                }
            },
            quick: {
                kicker: "CONFIGURACIÓN",
                title: "Inicio Rápido y Formatos de Salida",
                subtitle: "Estructura modular para asMSX 1.2 o superior con reserva unificada de RAM en Página 3 para cartucho y BASIC.",
                treeTitle: "Estructura de Directorios",
                buildTitle: "Selección de Formato y Compilación",
                buildDesc: "Descomenta exactamente un formato en <code>msx_ngine_template.asm</code> y ensambla con <code>asmsx</code>. Mantén <code>ngn_consts.asm</code> y <code>ngn_boot.asm</code> antes del código de usuario para que el arranque ROM resida siempre en Página 1 (<code>$4000&ndash;$7FFF</code>).",
                orgTitle: "Estrategia Unificada .ORG $C000",
                orgDesc: "Todos los formatos fijan por defecto <code>.ORG $C000</code> (<code>$C000&ndash;$C8F4</code>), manteniendo las variables bajo <code>HIMEM</code> incluso cuando una Disk-ROM baja <code>HIMEM</code> a <code>$Dxxx&ndash;$E2xx</code>. Proyectos solo-cinta pueden reubicar <code>.ORG</code> en <code>formats/*.asm</code>."
            },
            gfx: {
                kicker: "PIPELINE DE ASSETS",
                title: "MSX GFX Converter (ZX0 / N'gine)",
                subtitle: "Herramienta web compañera diseñada para generar flujos ZX0 exactos compatibles con NGN_BACKGROUND_CREATE_ZX0 y NGN_SPRITE_LOAD_DATA_ZX0.",
                bgTitle: "Fondos (256×192)",
                bgDesc: "Divide la pantalla 256×192 en 3 bancos (8×32 tiles c/u), cuantiza cada tira de 8×1 píxeles a 2 colores resaltando attribute clash en tiempo real, deduplica tiles idénticos por banco y emite 9 flujos ZX0 secuenciales: <code>CHR_0..2</code>, <code>CLR_0..2</code> y <code>NAM_0..2</code>.",
                sprTitle: "Sprites 8×8 y 16×16",
                sprDesc: "Extrae fotogramas desde tiras verticales, horizontales o rejilla con transparencia configurable (Alpha, Negro, Magenta o Auto). Los sprites 16×16 se empaquetan en orden hardware MSX (<strong>TL → BL → TR → BR</strong>, 32 bytes/frame) y se comprimen en ZX0.",
                bmpTitle: "BMP Indexado y Verificación ZX0",
                bmpDesc: "Soporta BMP indexado 4bpp/8bpp sin compresión (detectando paleta MSX estándar <code>1&ndash;15</code> y Photoshop NightFox <code>0&ndash;14 &rarr; 1&ndash;15</code>), reimporta ficheros <code>.ASM</code> ZX0/Raw modernos y verifica bit a bit cada salida simulando <code>dzx0_standard.asm</code>.",
                exampleLabel: "Carga en Z80 de la salida de MSX GFX Converter"
            },
            api: {
                kicker: "MANUAL DE REFERENCIA",
                title: "Referencia de la API por Módulos",
                subtitle: "Convenciones exactas de llamada, registros de entrada/salida, registros modificados, notas de hardware y ejemplos Z80 listos para copiar.",
                searchPlaceholder: "Filtrar rutinas, registros o palabras clave (pulsa /)...",
                filterAll: "Todos los Módulos",
                empty: "Ninguna rutina coincide con el filtro de búsqueda actual."
            },
            hid: {
                kicker: "SISTEMA DE ENTRADA",
                title: "Máquina de Estados HID y Constantes",
                subtitle: "Tanto las teclas (NGN_KEY_*) como las direcciones/botones de joystick (NGN_JOY*) comparten la misma máquina de estados de 4 bits.",
                stateTitle: "Máscaras de Bits y Constantes",
                colConstant: "Constante",
                colBinary: "Binario",
                colHex: "Hex",
                colMeaning: "Significado del Estado",
                stateIdle: "Sin pulsar (reposo)",
                statePressed: "Recién pulsada en este frame (LAST | PRESS | HELD)",
                stateHeld: "Mantenida desde el frame anterior (LAST | HELD)",
                stateReleased: "Recién soltada en este frame (UP)",
                masksNote: "Máscaras individuales: <code>NGN_KEY_STATE_HELD</code> (1), <code>NGN_KEY_STATE_PRESS</code> (2), <code>NGN_KEY_STATE_UP</code> (4), <code>NGN_KEY_STATE_LAST</code> (8).",
                usageTitle: "Lectura de Flancos y Pulsación Continua",
                matrixToggle: "Mostrar Mapa Completo de Teclas y Joysticks (89 Teclas + 12 Entradas Joystick)",
                joyVarsTitle: "Variables de Joystick (ngn_vars.asm)"
            },
            hw: {
                kicker: "HARDWARE Y BUENAS PRÁCTICAS",
                title: "Garantías de Arquitectura y Game Loop",
                subtitle: "Decisiones de diseño integradas en N'gine v1.0.0 para evitar fallos clásicos del hardware MSX.",
                vsyncTitle: "H.TIMI frente a H.KEYI",
                vsyncDesc: "Leer S#0 del VDP dentro de <code>H.KEYI</code> ($FD9A) borra el flag de VSYNC y rompe <code>H.TIMI</code> / <code>JIFFY</code>. N'gine se encadena de forma segura en <code>H.TIMI</code> ($FD9F), preservando el hook anterior de 5 bytes.",
                ldirvmTitle: "Protección BC=0 en LDIRVM",
                ldirvmDesc: "La rutina <code>LDIRVM</code> de BIOS interpreta <code>BC = 0</code> como 65.536 bytes. Los cargadores ZX0 de fondos y sprites omiten <code>LDIRVM</code> si el tamaño descomprimido es cero.",
                psgTitle: "Dirección de Puertos I/O",
                psgDesc: "El registro 7 del PSG debe mantener Bit 7 = <code>1</code> (Puerto B salida) y Bit 6 = <code>0</code> (Puerto A entrada). <code>NGN_PSG_INIT</code> fuerza <code>$B8</code> para evitar cortocircuitos.",
                ramTitle: "Página 3 y Arranque ROM",
                ramDesc: "El arranque ROM usa <code>H.STKE</code> para mover <code>SP</code> a <code>HIMEM</code> antes de mapear Página 2, manteniendo la pila lejos de las variables en <code>$C000&ndash;$C8F4</code>.",
                loopTitle: "Bucle Principal Recomendado (SCREEN 2 + Sprites 16×16)"
            },
            modules: {
                all: "Todos",
                boot: "Arranque y Start",
                system: "Sistema y VSYNC",
                screen: "Pantalla",
                text: "Texto y BCD",
                keyboard: "Teclado",
                psg: "PSG y Joystick",
                background: "Fondos",
                sprite: "Sprites",
                math: "Matemáticas",
                zx0: "ZX0"
            },
            ui: {
                copy: "Copiar",
                copied: "¡Copiado!",
                routinesSingular: "rutina",
                routinesPlural: "rutinas",
                abiIn: "ENTRADA",
                abiOut: "SALIDA",
                abiMod: "MODIFICA",
                notePrefix: "Nota:",
                exampleTitle: "Ejemplo de uso Z80",
                matrixShow: "Mostrar Mapa Completo de Teclas y Joysticks (89 Teclas + 12 Entradas Joystick)",
                matrixHide: "Ocultar Mapa Completo de Teclas y Joysticks",
                rowPrefix: "Fila"
            }
        }
    };
})();
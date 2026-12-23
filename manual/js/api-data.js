/* *****************************************************************************
 *
 *  N'gine for MSX (Z80 Assembly) — API & HID Reference Data (EN / ES)
 *  Version 1.0.2
 *
 *  (C) 2027 Cesar Rincon "NightFox" | https://nightfoxandco.com
 *  Licensed under the MIT License
 *
 * ****************************************************************************/

(() => {
    "use strict";

    window.NGN_API_ROUTINES = [
        /* ================================================================== */
        /* BOOT & START                                                       */
        /* ================================================================== */
        {
            id: "program-start-address",
            module: "boot",
            file: "ngn_boot.asm",
            badge: "ENTRY",
            name: "PROGRAM_START_ADDRESS",
            desc: {
                en: "Primary .START entry point. On ROM builds, guards against mirrored double INIT, detects Page 1 Slot ID (ExxxSSPP), hooks H.STKE ($FEDA), relocates SP to HIMEM, and maps Page 2 before launching FUNCTION_MAIN.",
                es: "Punto de entrada principal (.START). En ROM evita ejecuciones duplicadas en cartuchos espejados, detecta el Slot ID de Página 1 (ExxxSSPP), engancha H.STKE ($FEDA), mueve SP a HIMEM y mapea Página 2 antes de saltar a FUNCTION_MAIN."
            },
            input: {
                en: "None (invoked automatically by MSX BIOS INIT or BASIC BLOAD ,R)",
                es: "Ninguna (invocado automáticamente por BIOS INIT o BASIC BLOAD ,R)"
            },
            output: {
                en: "Transfers control to FUNCTION_MAIN",
                es: "Transfiere la ejecución a FUNCTION_MAIN"
            },
            modifies: ["AF", "BC", "DE", "HL", "SP"],
            note: {
                en: "Include ngn_boot.asm before user code/data so it always resides in Page 1 ($4000-$7FFF).",
                es: "Incluye ngn_boot.asm antes del código/datos de usuario para asegurar que resida en Página 1 ($4000-$7FFF)."
            },
            code: `; Inside msx_ngine_template.asm:\n.INCLUDE "ngn/ngn_consts.asm"\n.INCLUDE "ngn/ngn_boot.asm"`
        },
        {
            id: "ngn-start",
            module: "boot",
            file: "ngn_start.asm",
            badge: "INIT",
            name: "NGN_START",
            desc: {
                en: "Master library initializer. Waits for floppy motor spin-down (BASIC/CAS builds only), clears HID arrays and sprite shadow RAM ($D0), seeds the PRNG (R ^ JIFFY + 13), installs the H.TIMI VSYNC hook, silences PSG, and disables key-click.",
                es: "Inicializador maestro de la librería. Espera el frenado de la disquetera (solo en BASIC/CAS), limpia arrays HID y tabla sombra de sprites ($D0), inicializa la semilla PRNG (R ^ JIFFY + 13), instala el hook H.TIMI, silencia el PSG y desactiva el clic de teclado."
            },
            input: { en: "None", es: "Ninguna" },
            output: {
                en: "Library ready, H.TIMI hook active, PSG muted, EI active",
                es: "Librería lista, hook H.TIMI activo, PSG silenciado, EI activo"
            },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Skips the 120-interrupt floppy wait automatically when OUTPUT_FORMAT == OUTPUT_FORMAT_ROM.",
                es: "Omite automáticamente la espera de 120 interrupciones cuando OUTPUT_FORMAT == OUTPUT_FORMAT_ROM."
            },
            code: `FUNCTION_MAIN:\n    call NGN_START\n    ; Library is now initialized and ready`
        },

        /* ================================================================== */
        /* SYSTEM & VSYNC                                                     */
        /* ================================================================== */
        {
            id: "ngn-wait-startup",
            module: "system",
            file: "ngn_system.asm",
            badge: "TIMING",
            name: "NGN_WAIT_FOR_START_UP_INTERRUPTS",
            desc: {
                en: "Waits for 120 VDP interrupts (~2.0s NTSC / ~2.4s PAL) using HALT so floppy drive motors spin down cleanly after BASIC loading.",
                es: "Espera 120 interrupciones del VDP (~2,0s NTSC / ~2,4s PAL) mediante HALT para que el motor de la disquetera se detenga tras cargar desde BASIC."
            },
            input: { en: "None", es: "Ninguna" },
            output: { en: "Interrupts enabled (EI)", es: "Interrupciones habilitadas (EI)" },
            modifies: ["AF", "B"],
            note: null,
            code: `call NGN_WAIT_FOR_START_UP_INTERRUPTS`
        },
        {
            id: "ngn-vsync-hook-on",
            module: "system",
            file: "ngn_system.asm",
            badge: "H.TIMI SAFE",
            name: "NGN_SYSTEM_VSYNC_HOOK_ON",
            desc: {
                en: "Backs up the existing 5-byte H.TIMI ($FD9F) hook into NGN_H_TIMI_BACKUP and chains NGN_SYSTEM_VSYNC_ISR without reading VDP S#0 inside H.KEYI, keeping JIFFY and BIOS timers intact.",
                es: "Guarda los 5 bytes originales de H.TIMI ($FD9F) en NGN_H_TIMI_BACKUP y encadena NGN_SYSTEM_VSYNC_ISR sin leer S#0 en H.KEYI, manteniendo intactos JIFFY y los timers de BIOS."
            },
            input: { en: "None", es: "Ninguna" },
            output: {
                en: "NGN_H_TIMI_ACTIVE = 1, EI active",
                es: "NGN_H_TIMI_ACTIVE = 1, EI activo"
            },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Idempotent: safely returns if already installed.",
                es: "Idempotente: retorna sin sobrescribir el backup si ya estaba activo."
            },
            code: `call NGN_SYSTEM_VSYNC_HOOK_ON`
        },
        {
            id: "ngn-vsync-hook-off",
            module: "system",
            file: "ngn_system.asm",
            badge: "H.TIMI SAFE",
            name: "NGN_SYSTEM_VSYNC_HOOK_OFF",
            desc: {
                en: "Uninstalls the N'gine VSYNC handler and restores the original 5-byte H.TIMI ($FD9F) hook.",
                es: "Desinstala el manejador VSYNC de N'gine y restaura los 5 bytes originales del hook H.TIMI ($FD9F)."
            },
            input: { en: "None", es: "Ninguna" },
            output: {
                en: "NGN_H_TIMI_ACTIVE = 0, EI active",
                es: "NGN_H_TIMI_ACTIVE = 0, EI activo"
            },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Always call before returning to BASIC or resetting if needed.",
                es: "Conviene llamarla antes de devolver control a BASIC o reiniciar."
            },
            code: `call NGN_SYSTEM_VSYNC_HOOK_OFF\njp CHKRAM`
        },
        {
            id: "ngn-wait-vsync",
            module: "system",
            file: "ngn_system.asm",
            badge: "VSYNC",
            name: "NGN_SYSTEM_WAIT_VSYNC",
            desc: {
                en: "Synchronizes execution to the next confirmed VDP vertical blank using NGN_VSYNC_FLAG. Ignores spurious non-VDP interrupts; falls back to single HALT if the hook is inactive.",
                es: "Sincroniza la ejecución con el siguiente VBLANK confirmado del VDP mediante NGN_VSYNC_FLAG. Ignora interrupciones no-VDP; recurre a un HALT simple si el hook está desactivado."
            },
            input: { en: "None", es: "Ninguna" },
            output: { en: "NGN_VSYNC_FLAG cleared", es: "NGN_VSYNC_FLAG limpiado" },
            modifies: ["AF"],
            note: null,
            code: `@@LOOP:\n    call NGN_SYSTEM_WAIT_VSYNC\n    call NGN_SPRITE_UPDATE`
        },
        {
            id: "ngn-random",
            module: "system",
            file: "ngn_system.asm",
            badge: "PRNG",
            name: "NGN_SYSTEM_RANDOM_NUMBER",
            desc: {
                en: "Generates a pseudo-random 8-bit unsigned byte (0-255) using a full-period 256-state LCG (seed * 5 + 17) with bijective nibble whitening.",
                es: "Genera un byte pseudoaleatorio sin signo (0-255) usando un LCG de período completo de 256 estados (seed * 5 + 17) con blanqueo biyectivo de nibbles."
            },
            input: {
                en: "None (uses and updates NGN_RANDOM_SEED)",
                es: "Ninguna (lee y actualiza NGN_RANDOM_SEED)"
            },
            output: {
                en: "A = Pseudo-random byte (0-255)",
                es: "A = Número pseudoaleatorio (0-255)"
            },
            modifies: ["AF", "B"],
            note: null,
            code: `call NGN_SYSTEM_RANDOM_NUMBER\nand $0F                 ; Clamp to 0-15`
        },

        /* ================================================================== */
        /* SCREEN                                                             */
        /* ================================================================== */
        {
            id: "ngn-screen-mode-0",
            module: "screen",
            file: "ngn_screen.asm",
            badge: "VDP",
            name: "NGN_SCREEN_SET_MODE_0",
            desc: {
                en: "Initializes SCREEN 0 (40x24 text on MSX1, up to 80x24 on MSX2+) at the requested width and colors (no hardware sprites in SCREEN 0).",
                es: "Inicializa SCREEN 0 (texto 40x24 en MSX1, hasta 80x24 en MSX2+) con el ancho y colores indicados (sin sprites hardware en SCREEN 0)."
            },
            input: {
                en: "B = FG color, C = BG color, D = Border, E = Columns (1-40/80)",
                es: "B = Color texto, C = Color fondo, D = Borde, E = Columnas (1-40/80)"
            },
            output: { en: "VDP configured in SCREEN 0", es: "VDP configurado en SCREEN 0" },
            modifies: ["AF", "BC", "DE", "HL"],
            note: null,
            code: `ld bc, $0F04            ; White on Dark Blue\nld de, $0128            ; Black border, 40 columns\ncall NGN_SCREEN_SET_MODE_0`
        },
        {
            id: "ngn-screen-mode-1",
            module: "screen",
            file: "ngn_screen.asm",
            badge: "VDP",
            name: "NGN_SCREEN_SET_MODE_1",
            desc: {
                en: "Initializes SCREEN 1 (32x24 tile/text mode, sprites enabled at 8x8 unmagnified by default), updates LINL32, and applies colors.",
                es: "Inicializa SCREEN 1 (modo texto/tiles 32x24, sprites 8x8 sin magnificar por defecto), actualiza LINL32 y aplica colores."
            },
            input: {
                en: "B = FG color, C = BG color, D = Border, E = Columns (1-32)",
                es: "B = Color frente, C = Color fondo, D = Borde, E = Columnas (1-32)"
            },
            output: { en: "VDP configured in SCREEN 1", es: "VDP configurado en SCREEN 1" },
            modifies: ["AF", "BC", "DE", "HL"],
            note: null,
            code: `ld bc, $0F01            ; White on Black\nld de, $0120            ; Black border, 32 columns\ncall NGN_SCREEN_SET_MODE_1`
        },
        {
            id: "ngn-screen-mode-2",
            module: "screen",
            file: "ngn_screen.asm",
            badge: "VDP",
            name: "NGN_SCREEN_SET_MODE_2",
            desc: {
                en: "Initializes SCREEN 2 (256x192 Graphics 1 mode, sprites enabled at 8x8 unmagnified by default), clears VRAM, and applies default colors.",
                es: "Inicializa SCREEN 2 (modo gráfico 256x192, sprites 8x8 sin magnificar por defecto), limpia la VRAM y aplica los colores."
            },
            input: {
                en: "B = FG color, C = BG color, D = Border (E unused)",
                es: "B = Color frente, C = Color fondo, D = Borde (E sin uso)"
            },
            output: { en: "VDP configured in SCREEN 2", es: "VDP configurado en SCREEN 2" },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Call NGN_SPRITE_MODE_* AFTER this routine if you need 16x16 or magnified sprites.",
                es: "Llama a NGN_SPRITE_MODE_* DESPUÉS de esta rutina si necesitas sprites 16x16 o magnificados."
            },
            code: `ld bc, $0F01\nld de, $0100\ncall NGN_SCREEN_SET_MODE_2\ncall NGN_SPRITE_MODE_16x16`
        },
        {
            id: "ngn-screen-mode-3",
            module: "screen",
            file: "ngn_screen.asm",
            badge: "VDP",
            name: "NGN_SCREEN_SET_MODE_3",
            desc: {
                en: "Initializes SCREEN 3 (64x48 Multicolor mode, sprites enabled at 8x8 unmagnified by default) and applies colors.",
                es: "Inicializa SCREEN 3 (modo Multicolor 64x48, sprites 8x8 sin magnificar por defecto) y aplica colores."
            },
            input: {
                en: "B = FG color, C = BG color, D = Border (E unused)",
                es: "B = Color frente, C = Color fondo, D = Borde (E sin uso)"
            },
            output: { en: "VDP configured in SCREEN 3", es: "VDP configurado en SCREEN 3" },
            modifies: ["AF", "BC", "DE", "HL"],
            note: null,
            code: `ld bc, $0F01\nld de, $0100\ncall NGN_SCREEN_SET_MODE_3`
        },
        {
            id: "ngn-screen-keys",
            module: "screen",
            file: "ngn_screen.asm",
            badge: "BIOS",
            name: "NGN_SCREEN_KEYS_ON / NGN_SCREEN_KEYS_OFF",
            desc: {
                en: "Shows (DSPFNK) or hides (ERAFNK) the bottom-row BASIC function key labels on SCREEN 0/1.",
                es: "Muestra (DSPFNK) u oculta (ERAFNK) la barra inferior de teclas de función en SCREEN 0/1."
            },
            input: { en: "None", es: "Ninguna" },
            output: { en: "Function key bar toggled", es: "Barra de teclas de función actualizada" },
            modifies: ["AF", "BC", "DE", "HL"],
            note: null,
            code: `call NGN_SCREEN_KEYS_OFF`
        },

        /* ================================================================== */
        /* TEXT & BCD                                                         */
        /* ================================================================== */
        {
            id: "ngn-text-print",
            module: "text",
            file: "ngn_text.asm",
            badge: "TEXT",
            name: "NGN_TEXT_PRINT",
            desc: {
                en: "Prints a null-terminated ($00) ASCII string at the current cursor position using BIOS CHPUT.",
                es: "Imprime una cadena ASCII terminada en $00 en la posición actual del cursor mediante BIOS CHPUT."
            },
            input: {
                en: "HL = Pointer to $00-terminated string",
                es: "HL = Puntero a la cadena terminada en $00"
            },
            output: {
                en: "HL = Points to terminating $00 byte",
                es: "HL = Apunta al byte $00 final"
            },
            modifies: ["AF", "BC", "DE", "HL"],
            note: null,
            code: `ld hl, TEXT_HELLO_WORLD\ncall NGN_TEXT_PRINT`
        },
        {
            id: "ngn-text-print-bcd",
            module: "text",
            file: "ngn_text.asm",
            badge: "BCD",
            name: "NGN_TEXT_PRINT_BCD",
            desc: {
                en: "Prints a 5-digit packed BCD number (0-99,999) with optional '-' sign and right-aligned zero-padding width (0-5). Zero RAM scratchpad footprint.",
                es: "Imprime un número BCD empaquetado de 5 dígitos (0-99.999) con signo '-' opcional y ancho mínimo de ceros alineado a la derecha (0-5). Sin usar RAM temporal."
            },
            input: {
                en: "B[7]=Sign, B[6-4]=MinWidth(0-5), B[3-0]=10k; C=1k/100; D=10/1",
                es: "B[7]=Signo, B[6-4]=Ceros(0-5), B[3-0]=10k; C=1k/100; D=10/1"
            },
            output: {
                en: "Formatted ASCII digits printed via CHPUT",
                es: "Dígitos formateados impresos vía CHPUT"
            },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Does NOT touch NGN_RAM_BUFFER or NGN_TEMP_VAR. Example: B=$50, C=$00, D=$42 prints '00042'.",
                es: "NO modifica NGN_RAM_BUFFER ni NGN_TEMP_VAR. Ejemplo: B=$50, C=$00, D=$42 imprime '00042'."
            },
            code: `ld b, $50               ; 5-digit zero padding, positive\nld c, $01               ; 1xx\nld d, $23               ; x23 -> prints "00123"\ncall NGN_TEXT_PRINT_BCD`
        },
        {
            id: "ngn-text-print-int",
            module: "text",
            file: "ngn_text.asm",
            badge: "DOUBLE DABBLE",
            name: "NGN_TEXT_PRINT_INTEGER",
            desc: {
                en: "Converts an unsigned 16-bit integer (0-65,535) in BC to packed BCD using Double Dabble (ADC + DAA) and prints it via NGN_TEXT_PRINT_BCD.",
                es: "Convierte un entero sin signo de 16 bits (0-65.535) en BC a BCD mediante Double Dabble (ADC + DAA) y lo imprime con NGN_TEXT_PRINT_BCD."
            },
            input: {
                en: "BC = Unsigned 16-bit integer ($0000-$FFFF)",
                es: "BC = Entero sin signo de 16 bits ($0000-$FFFF)"
            },
            output: { en: "Decimal integer printed via CHPUT", es: "Entero decimal impreso vía CHPUT" },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Uses NGN_TEMP_VAR[0..2] (3 bytes) as scratchpad.",
                es: "Usa 3 bytes temporales en NGN_TEMP_VAR[0..2]."
            },
            code: `ld bc, 12345\ncall NGN_TEXT_PRINT_INTEGER`
        },
        {
            id: "ngn-text-utils",
            module: "text",
            file: "ngn_text.asm",
            badge: "CURSOR",
            name: "NGN_TEXT_POSITION / CLS / COLOR / WIDTH",
            desc: {
                en: "Text helpers: POSITION (1-based H=X, L=Y via POSIT), CLS (sets Z=1 then BIOS CLS), COLOR (B=FG, C=BG via CHGCLR), WIDTH (A -> LINL40), WIDTH_32 (A -> LINL32).",
                es: "Utilidades de texto: POSITION (H=X, L=Y en base 1 vía POSIT), CLS (Z=1 + BIOS CLS), COLOR (B=FG, C=BG vía CHGCLR), WIDTH (A -> LINL40), WIDTH_32 (A -> LINL32)."
            },
            input: {
                en: "POSITION: H=X(1+), L=Y(1+) | COLOR: B=FG, C=BG | WIDTH*: A=cols",
                es: "POSITION: H=X(1+), L=Y(1+) | COLOR: B=FG, C=BG | WIDTH*: A=cols"
            },
            output: { en: "Cursor, screen, or BIOS variables updated", es: "Cursor, pantalla o variables BIOS actualizadas" },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "NGN_TEXT_WIDTH and NGN_TEXT_WIDTH_32 modify zero CPU registers.",
                es: "NGN_TEXT_WIDTH y NGN_TEXT_WIDTH_32 no modifican ningún registro de la CPU."
            },
            code: `call NGN_TEXT_CLS\nld hl, $0F0B            ; X=15, Y=11 (1-based)\ncall NGN_TEXT_POSITION`
        },

        /* ================================================================== */
        /* KEYBOARD                                                           */
        /* ================================================================== */
        {
            id: "ngn-keyboard-read",
            module: "keyboard",
            file: "ngn_keyboard.asm",
            badge: "ATOMIC 11-ROW",
            name: "NGN_KEYBOARD_READ",
            desc: {
                en: "Scans all 11 matrix rows (88 keys) plus NGN_KEY_ANY using one PPI read per row, updates 4-bit edge/held state machines, and flushes BIOS keyboard buffer via KILBUF.",
                es: "Escanea las 11 filas (88 teclas) más NGN_KEY_ANY con una sola lectura de puerto por fila, actualiza los 4 bits de estado y limpia el buffer de teclado vía KILBUF."
            },
            input: { en: "None", es: "Ninguna" },
            output: {
                en: "Updates all 89 NGN_KEY_* state bytes (EI active)",
                es: "Actualiza los 89 bytes de estado NGN_KEY_* (EI activo)"
            },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Disables interrupts only for ~56 T-states per row around PPI $AA/$A9 I/O while preserving bits 4-7 of port $AA.",
                es: "Solo desactiva interrupciones ~56 T-states por fila en el acceso $AA/$A9, preservando los bits 4-7 del puerto $AA."
            },
            code: `call NGN_KEYBOARD_READ\nld a, [NGN_KEY_SPACE]\nand NGN_KEY_STATE_PRESS\njr nz, PLAYER_FIRE`
        },

        /* ================================================================== */
        /* PSG & JOYSTICK                                                     */
        /* ================================================================== */
        {
            id: "ngn-psg-command",
            module: "psg",
            file: "ngn_psg.asm",
            badge: "AUDIO I/O",
            name: "NGN_PSG_COMMAND",
            desc: {
                en: "Writes a byte C to PSG register B ($A0/$A1) with interrupts temporarily disabled.",
                es: "Escribe el dato C en el registro B del PSG ($A0/$A1) con interrupciones deshabilitadas temporalmente."
            },
            input: {
                en: "B = PSG Register (0-15), C = Data byte",
                es: "B = Registro PSG (0-15), C = Dato a escribir"
            },
            output: { en: "EI active", es: "EI activo" },
            modifies: ["AF"],
            note: {
                en: "When writing Register 7, always keep Bit 7 = 1 and Bit 6 = 0 to prevent MSX hardware damage.",
                es: "Al escribir en el Registro 7, mantén siempre Bit 7 = 1 y Bit 6 = 0 para evitar daños físicos en el MSX."
            },
            code: `ld b, 8                 ; Channel A Volume\nld c, 15                ; Max volume\ncall NGN_PSG_COMMAND`
        },
        {
            id: "ngn-psg-init",
            module: "psg",
            file: "ngn_psg.asm",
            badge: "AUDIO INIT",
            name: "NGN_PSG_INIT",
            desc: {
                en: "Resets PSG registers R0-R13: silences channels A/B/C (vol=0), clears periods, noise, and envelope registers, and enforces safe I/O direction in R7 ($B8).",
                es: "Reinicia los registros R0-R13 del PSG: silencia los 3 canales (vol=0), limpia periodos, ruido y envolvente, y fija R7 = $B8 de forma segura."
            },
            input: { en: "None", es: "Ninguna" },
            output: { en: "PSG muted and reset, EI active", es: "PSG silenciado y reiniciado, EI activo" },
            modifies: ["AF", "BC"],
            note: null,
            code: `call NGN_PSG_INIT`
        },
        {
            id: "ngn-psg-joy",
            module: "psg",
            file: "ngn_psg.asm",
            badge: "JOYSTICK",
            name: "NGN_PSG_READ_JOY1 / NGN_PSG_READ_JOY2",
            desc: {
                en: "Reads Joystick Port 1 or 2 via PSG R15/R14 (preserving Kana LED bit 7) and updates NGN_JOYx_UP..TG2 with 4-bit edge/held state flags.",
                es: "Lee el puerto de Joystick 1 o 2 vía PSG R15/R14 (preservando el bit 7 del LED Kana) y actualiza NGN_JOYx_UP..TG2 con los 4 bits de estado."
            },
            input: { en: "None", es: "Ninguna" },
            output: {
                en: "Updates NGN_JOY1_* or NGN_JOY2_* (6 bytes each), EI active",
                es: "Actualiza NGN_JOY1_* o NGN_JOY2_* (6 bytes c/u), EI activo"
            },
            modifies: ["AF", "BC", "HL"],
            note: null,
            code: `call NGN_PSG_READ_JOY1\nld a, [NGN_JOY1_TG1]\nand NGN_KEY_STATE_PRESS\njr nz, SHOOT_ACTION`
        },

        /* ================================================================== */
        /* BACKGROUNDS                                                        */
        /* ================================================================== */
        {
            id: "ngn-bg-create-zx0",
            module: "background",
            file: "ngn_background.asm",
            badge: "SCREEN 2",
            name: "NGN_BACKGROUND_CREATE_ZX0",
            desc: {
                en: "Disables display (DISSCR), sequentially decompresses 9 ZX0 streams (CHR_0..2, CLR_0..2, NAM_0..2) into NGN_RAM_BUFFER, uploads each to SCREEN 2 VRAM via LDIRVM, and re-enables display.",
                es: "Apaga la pantalla (DISSCR), descomprime secuencialmente 9 flujos ZX0 (CHR_0..2, CLR_0..2, NAM_0..2) en NGN_RAM_BUFFER, los sube a VRAM SCREEN 2 con LDIRVM y reactiva la pantalla."
            },
            input: {
                en: "HL = Source address of 9 packed ZX0 streams",
                es: "HL = Dirección origen de los 9 flujos ZX0 contiguos"
            },
            output: {
                en: "VRAM updated, display & EI enabled",
                es: "VRAM cargada, pantalla y EI habilitados"
            },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Overwrites NGN_RAM_BUFFER. Each uncompressed bank must be <= 2048 bytes. Empty streams (BC=0) safely skip LDIRVM.",
                es: "Sobreescribe NGN_RAM_BUFFER. Cada banco descomprimido debe ser <= 2048 bytes. Protegido contra streams vacíos (BC=0)."
            },
            code: `ld hl, TITLE_IMAGE      ; Exported by MSX GFX Converter\ncall NGN_BACKGROUND_CREATE_ZX0`
        },

        /* ================================================================== */
        /* SPRITES                                                            */
        /* ================================================================== */
        {
            id: "ngn-sprite-mode",
            module: "sprite",
            file: "ngn_sprite.asm",
            badge: "VDP R1",
            name: "NGN_SPRITE_MODE_8x8 / 8x8_D / 16x16 / 16x16_D",
            desc: {
                en: "Sets hardware sprite size (8x8 or 16x16) and magnification (1x or 2x doubled) in VDP R1 and NGN_VDPR1.",
                es: "Configura el tamaño de sprites (8x8 o 16x16) y magnificación (1x o 2x doble) en VDP R1 y NGN_VDPR1."
            },
            input: { en: "None", es: "Ninguna" },
            output: { en: "VDP R1 updated, EI active", es: "VDP R1 actualizado, EI activo" },
            modifies: ["AF", "BC"],
            note: {
                en: "Always call after NGN_SCREEN_SET_MODE_*.",
                es: "Llamar siempre después de NGN_SCREEN_SET_MODE_*."
            },
            code: `call NGN_SPRITE_MODE_16x16`
        },
        {
            id: "ngn-sprite-reset-update",
            module: "sprite",
            file: "ngn_sprite.asm",
            badge: "VRAM",
            name: "NGN_SPRITE_RESET / NGN_SPRITE_UPDATE",
            desc: {
                en: "RESET calls BIOS CLRSPR and mirrors the 128-byte table back to RAM. UPDATE uploads NGN_SPRITE_00..31 (128 bytes) from RAM to VRAM NGN_SPRATR ($1B00).",
                es: "RESET llama a CLRSPR de BIOS y sincroniza los 128 bytes a RAM. UPDATE sube NGN_SPRITE_00..31 (128 bytes) desde RAM a VRAM NGN_SPRATR ($1B00)."
            },
            input: { en: "None", es: "Ninguna" },
            output: {
                en: "RESET: RAM/VRAM cleared | UPDATE: VRAM SPRATR updated",
                es: "RESET: RAM/VRAM limpiados | UPDATE: VRAM SPRATR actualizada"
            },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Call NGN_SPRITE_RESET only in SCREEN 1, 2, or 3 (CLRSPR is a no-op in SCREEN 0). Call UPDATE during VBLANK.",
                es: "Llama a RESET solo en SCREEN 1, 2 o 3 (CLRSPR no hace nada en SCREEN 0). Llama a UPDATE en VBLANK."
            },
            code: `call NGN_SYSTEM_WAIT_VSYNC\ncall NGN_SPRITE_UPDATE`
        },
        {
            id: "ngn-sprite-load-zx0",
            module: "sprite",
            file: "ngn_sprite.asm",
            badge: "O(1) VRAM",
            name: "NGN_SPRITE_LOAD_DATA_ZX0",
            desc: {
                en: "Decompresses ZX0 sprite patterns into NGN_RAM_BUFFER and uploads them to VRAM NGN_SPRTBL ($3800) at slot B using O(1) shift address math and a BC=0 guard.",
                es: "Descomprime patrones ZX0 en NGN_RAM_BUFFER y los sube a VRAM NGN_SPRTBL ($3800) en el slot B mediante cálculo O(1) y guarda BC=0."
            },
            input: {
                en: "HL = ZX0 sprite data address, B = Pattern slot (0-255 in 8x8, 0-63 in 16x16)",
                es: "HL = Dirección ZX0 de sprites, B = Slot de patrón (0-255 en 8x8, 0-63 en 16x16)"
            },
            output: { en: "VRAM SPRTBL populated", es: "Patrones cargados en VRAM SPRTBL" },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Overwrites NGN_RAM_BUFFER (max 2048 bytes uncompressed).",
                es: "Sobreescribe NGN_RAM_BUFFER (máx. 2048 bytes descomprimidos)."
            },
            code: `ld hl, HERO_SPRITE\nld b, 0\ncall NGN_SPRITE_LOAD_DATA_ZX0`
        },
        {
            id: "ngn-sprite-create-ptr",
            module: "sprite",
            file: "ngn_sprite.asm",
            badge: "SHADOW RAM",
            name: "NGN_SPRITE_CREATE / NGN_SPRITE_GET_PTR",
            desc: {
                en: "CREATE writes [Y, X, Pattern, Color/EC] to slot A (auto-scaling pattern x4 in 16x16 mode). GET_PTR converts slot index A (0-31) into RAM address HL while preserving BC.",
                es: "CREATE escribe [Y, X, Patrón, Color/EC] en el slot A (escalando patrón x4 en modo 16x16). GET_PTR convierte el índice A (0-31) en la dirección HL preservando BC."
            },
            input: {
                en: "CREATE: A=slot(0-31), B=pattern, C=color, D=X, E=Y | GET_PTR: A=slot(0-31)",
                es: "CREATE: A=slot(0-31), B=patrón, C=color, D=X, E=Y | GET_PTR: A=slot(0-31)"
            },
            output: {
                en: "CREATE: Shadow RAM updated | GET_PTR: HL = NGN_SPRITE_XX",
                es: "CREATE: RAM sombra actualizada | GET_PTR: HL = NGN_SPRITE_XX"
            },
            modifies: ["AF", "BC (CREATE only)", "DE", "HL"],
            note: null,
            code: `ld a, 0                 ; Sprite 0\nld b, 1                 ; Pattern 1 (auto x4 if 16x16)\nld c, 15                ; White\nld de, $8060            ; X=128, Y=96\ncall NGN_SPRITE_CREATE`
        },
        {
            id: "ngn-sprite-mutators",
            module: "sprite",
            file: "ngn_sprite.asm",
            badge: "FAST MUTATOR",
            name: "NGN_SPRITE_POSITION / COLOR / HIDE",
            desc: {
                en: "Fast shadow RAM mutators operating on HL = NGN_SPRITE_XX: POSITION (B=X, C=Y), COLOR (B=Color/EC), and HIDE (sets Y=$E0 off-screen without triggering $D0 termination).",
                es: "Mutadores rápidos en RAM sombra sobre HL = NGN_SPRITE_XX: POSITION (B=X, C=Y), COLOR (B=Color/EC) y HIDE (fija Y=$E0 fuera de pantalla sin activar el terminador $D0)."
            },
            input: {
                en: "HL = Sprite shadow ptr (from NGN_SPRITE_XX or NGN_SPRITE_GET_PTR); B/C params",
                es: "HL = Puntero sombra (NGN_SPRITE_XX o NGN_SPRITE_GET_PTR); params B/C"
            },
            output: { en: "Sprite shadow RAM entry updated", es: "Entrada del sprite actualizada en RAM" },
            modifies: ["HL (POSITION/COLOR)", "None (HIDE)"],
            note: null,
            code: `ld a, 0\ncall NGN_SPRITE_GET_PTR\nld b, 140               ; X\nld c, 100               ; Y\ncall NGN_SPRITE_POSITION`
        },

        /* ================================================================== */
        /* BCD MATH                                                           */
        /* ================================================================== */
        {
            id: "ngn-bcd-math",
            module: "math",
            file: "ngn_math.asm",
            badge: "3-BYTE BCD",
            name: "NGN_BCD_ADD / NGN_BCD_SUB",
            desc: {
                en: "Adds or subtracts two 3-byte little-endian packed BCD numbers (0 to 999,999), storing the result in [DE..DE+2] and returning overflow/borrow in Carry.",
                es: "Suma o resta dos números BCD empaquetados little-endian de 3 bytes (0 a 999.999), guardando el resultado en [DE..DE+2] y devolviendo overflow/borrow en Carry."
            },
            input: {
                en: "DE = Destination/base 3B BCD ptr, HL = Operand 3B BCD ptr",
                es: "DE = Puntero BCD base/destino (3B), HL = Puntero BCD operando (3B)"
            },
            output: {
                en: "[DE..DE+2] updated, DE = DE+3, HL = HL+3, CF = overflow/borrow",
                es: "[DE..DE+2] actualizado, DE = DE+3, HL = HL+3, CF = overflow/borrow"
            },
            modifies: ["AF", "B", "DE", "HL"],
            note: {
                en: "Keep values within 0-99,999 if displaying directly with NGN_TEXT_PRINT_BCD.",
                es: "Mantén valores entre 0 y 99.999 si vas a imprimirlos directamente con NGN_TEXT_PRINT_BCD."
            },
            code: `ld de, PLAYER_SCORE     ; 3-byte little-endian BCD\nld hl, POINTS_100       ; db $00, $01, $00\ncall NGN_BCD_ADD`
        },

        /* ================================================================== */
        /* ZX0                                                                */
        /* ================================================================== */
        {
            id: "ngn-zx0-decompress",
            module: "zx0",
            file: "ngn_zx0.asm",
            badge: "68B CORE",
            name: "NGN_ZX0_DECOMPRESS",
            desc: {
                en: "Standard 68-byte forward ZX0 decompressor by Einar Saukas. Decompresses streams from ROM or RAM into writable RAM.",
                es: "Descompresor estándar ZX0 de 68 bytes por Einar Saukas. Descomprime flujos desde ROM o RAM hacia RAM escribible."
            },
            input: {
                en: "HL = Compressed ZX0 source, DE = Uncompressed RAM destination",
                es: "HL = Origen ZX0 comprimido, DE = Destino en RAM"
            },
            output: {
                en: "HL = Byte after compressed stream, DE = Byte after decompressed output",
                es: "HL = Byte siguiente al stream comprimido, DE = Byte siguiente a la salida"
            },
            modifies: ["AF", "BC", "DE", "HL"],
            note: {
                en: "Uses up to 4 bytes of stack. Destination must be writable RAM and must not overlap unread input.",
                es: "Usa hasta 4 bytes de pila. El destino debe estar en RAM y no solaparse con el flujo de entrada."
            },
            code: `ld hl, MAP_DATA_ZX0\nld de, NGN_RAM_BUFFER\ncall NGN_ZX0_DECOMPRESS`
        }
    ];

    /* Complete 89-key matrix & 12-input joystick symbol map (ngn_vars.asm) */
    window.NGN_HID_MAP = {
        rows: [
            { row: 0, keys: ["NGN_KEY_0", "NGN_KEY_1", "NGN_KEY_2", "NGN_KEY_3", "NGN_KEY_4", "NGN_KEY_5", "NGN_KEY_6", "NGN_KEY_7"] },
            { row: 1, keys: ["NGN_KEY_8", "NGN_KEY_9", "NGN_KEY_MINUS", "NGN_KEY_EQUAL", "NGN_KEY_BACKSLASH", "NGN_KEY_LEFT_BRACKET", "NGN_KEY_RIGHT_BRACKET", "NGN_KEY_SEMICOLON"] },
            { row: 2, keys: ["NGN_KEY_APOSTROPHE", "NGN_KEY_GRAVE", "NGN_KEY_COMMA", "NGN_KEY_PERIOD", "NGN_KEY_SLASH", "NGN_KEY_DEAD", "NGN_KEY_A", "NGN_KEY_B"] },
            { row: 3, keys: ["NGN_KEY_C", "NGN_KEY_D", "NGN_KEY_E", "NGN_KEY_F", "NGN_KEY_G", "NGN_KEY_H", "NGN_KEY_I", "NGN_KEY_J"] },
            { row: 4, keys: ["NGN_KEY_K", "NGN_KEY_L", "NGN_KEY_M", "NGN_KEY_N", "NGN_KEY_O", "NGN_KEY_P", "NGN_KEY_Q", "NGN_KEY_R"] },
            { row: 5, keys: ["NGN_KEY_S", "NGN_KEY_T", "NGN_KEY_U", "NGN_KEY_V", "NGN_KEY_W", "NGN_KEY_X", "NGN_KEY_Y", "NGN_KEY_Z"] },
            { row: 6, keys: ["NGN_KEY_SHIFT", "NGN_KEY_CTRL", "NGN_KEY_GRAPH", "NGN_KEY_CAPS", "NGN_KEY_CODE", "NGN_KEY_F1", "NGN_KEY_F2", "NGN_KEY_F3"] },
            { row: 7, keys: ["NGN_KEY_F4", "NGN_KEY_F5", "NGN_KEY_ESC", "NGN_KEY_TAB", "NGN_KEY_STOP", "NGN_KEY_BS", "NGN_KEY_SELECT", "NGN_KEY_RETURN"] },
            { row: 8, keys: ["NGN_KEY_SPACE", "NGN_KEY_HOME", "NGN_KEY_INS", "NGN_KEY_DEL", "NGN_KEY_LEFT", "NGN_KEY_UP", "NGN_KEY_DOWN", "NGN_KEY_RIGHT"] },
            { row: 9, keys: ["NGN_KEY_NUM_ASTERISK", "NGN_KEY_NUM_PLUS", "NGN_KEY_NUM_SLASH", "NGN_KEY_NUM_0", "NGN_KEY_NUM_1", "NGN_KEY_NUM_2", "NGN_KEY_NUM_3", "NGN_KEY_NUM_4"] },
            { row: 10, keys: ["NGN_KEY_NUM_5", "NGN_KEY_NUM_6", "NGN_KEY_NUM_7", "NGN_KEY_NUM_8", "NGN_KEY_NUM_9", "NGN_KEY_NUM_MINUS", "NGN_KEY_NUM_COMMA", "NGN_KEY_NUM_PERIOD"] },
            { row: "Extra", keys: ["NGN_KEY_ANY"] }
        ],
        joysticks: [
            "NGN_JOY1_UP", "NGN_JOY1_DOWN", "NGN_JOY1_LEFT", "NGN_JOY1_RIGHT", "NGN_JOY1_TG1", "NGN_JOY1_TG2",
            "NGN_JOY2_UP", "NGN_JOY2_DOWN", "NGN_JOY2_LEFT", "NGN_JOY2_RIGHT", "NGN_JOY2_TG1", "NGN_JOY2_TG2"
        ]
    };
})();
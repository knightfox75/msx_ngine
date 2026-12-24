;*******************************************************************************
;
;   N'gine for MSX (Z80 Assembly)
;   Version 1.0.3
;
;   (C) 2027 Cesar Rincon "NightFox"
;   https://nightfoxandco.com
;   contact@nightfoxandco.com
;
;   Licensed under the MIT License
;   Compile with asMSX 1.2 or higher (https://github.com/Fubukimaru/asMSX)
;
;   Module: Library Initialization Entry Point
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; NGN_START
; ------------------------------------------------------------------------------
; Purpose:
;   Initializes the N'gine runtime library:
;     1. Waits for floppy motor spin-down interrupts on BASIC binary builds
;        (skipped on ROM and cassette builds for instant boot).
;     2. Clears keyboard, joystick, sprite shadow RAM, and hook state flags.
;     3. Seeds the PRNG with startup hardware entropy (R register + JIFFY).
;     4. Installs the non-destructive H.TIMI VSYNC hook.
;     5. Resets and silences the PSG sound chip.
;     6. Disables the MSX BIOS key-click sound (CLIKSW = 0).
;
; Input:
;   None
;
; Output:
;   All N'gine RAM variables initialized, H.TIMI VSYNC hook active, PSG muted.
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Call once at the start of FUNCTION_MAIN before using any NGN_* routines.
;   - Leaves interrupts enabled (EI).
; ------------------------------------------------------------------------------

NGN_START:

    IF (OUTPUT_FORMAT == 1)             ; 1 = BASIC binary (.BIN), no root symbol dependency
        ; Wait for floppy drive motor spin-down after BASIC BLOAD/RUN
        call NGN_WAIT_FOR_START_UP_INTERRUPTS
    ENDIF

    ; Reset all N'gine RAM variables and hook flags before installing hooks
    call @@INIT_VARIABLES

    ; Install safe H.TIMI VSYNC flag handler
    call NGN_SYSTEM_VSYNC_HOOK_ON

    ; Reset and silence PSG channels
    call NGN_PSG_INIT

    ; Disable BIOS keyboard click sound
    xor a
    ld [NGN_SYS_CLIKSW], a

    ret



; ------------------------------------------------------------------------------
; @@INIT_VARIABLES (Internal Helper)
; ------------------------------------------------------------------------------
; Purpose:
;   Clears keyboard/joystick state arrays, initializes all 32 sprite shadow
;   slots in RAM to off-screen (Y = $E0), clears VSYNC hook flags,
;   and initializes NGN_RANDOM_SEED.
;
; Input:
;   None
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

@@INIT_VARIABLES:

    ; Clear keyboard matrix state array (NGN_TOTAL_KEYS = 89 bytes)
    ld hl, NGN_KEY_0
    ld de, NGN_KEY_0 + 1
    ld bc, NGN_TOTAL_KEYS - 1
    ld [hl], NGN_INPUT_IDLE
    ldir

    ; Clear joystick state array (NGN_TOTAL_JOYKEYS = 12 bytes)
    ld hl, NGN_JOY1_UP
    ld de, NGN_JOY1_UP + 1
    ld bc, NGN_TOTAL_JOYKEYS - 1
    ld [hl], NGN_INPUT_IDLE
    ldir

    ; Initialize sprite shadow table in RAM (avoids BIOS CLRSPR no-op in SCREEN 0
    ; and avoids the MSX1 Y=$D0 terminator side effect for subsequent slots)
    ld hl, NGN_SPRITE_00
    ld b, NGN_SPRITE_MAX_COUNT           ; 32 sprite slots
    xor a
    @@INIT_SPRITES:
        ld [hl], NGN_SPRITE_OFFSCREEN_Y ; +0: Off-screen Y (matches NGN_SPRITE_HIDE)
        inc hl
        ld [hl], a                      ; +1: X = 0
        inc hl
        ld [hl], a                      ; +2: Pattern = 0
        inc hl
        ld [hl], a                      ; +3: Color = 0
        inc hl
        djnz @@INIT_SPRITES

    ; Ensure VSYNC hook state flags start cleanly at 0 before hook install
    xor a
    ld [NGN_VSYNC_FLAG], a
    ld [NGN_H_TIMI_ACTIVE], a

    ; Seed PRNG with Z80 refresh register (R) + BIOS frame counter (JIFFY)
    ld a, r
    ld b, a
    ld a, [NGN_SYS_JIFFY]
    xor b
    add a, 13
    ld [NGN_RANDOM_SEED], a

    ret



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_START_EOF:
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
;   Module: Application Main Loop (Template Example)
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; FUNCTION_MAIN
; ------------------------------------------------------------------------------
; Purpose:
;   Application entry point invoked by ngn_boot.asm after system/slot setup.
;   Initializes N'gine, sets SCREEN 0 (40 columns), prints a greeting message,
;   and waits until any key is pressed before rebooting via FUNCTION_EXIT.
;
; Input:
;   None
;
; Output:
;   Does not return (transfers control to FUNCTION_EXIT).
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

FUNCTION_MAIN:

    ; Initialize N'gine library
    call NGN_START

    ; Configure VDP to SCREEN 0 (40 columns)
    ld bc, $0F04                        ; B = Foreground (15: White), C = Background (4: Dark Blue)
    ld de, $0128                        ; D = Border (1: Black), E = Width (40 columns)
    call NGN_SCREEN_SET_MODE_0

    ; Blank display while updating screen text
    call DISSCR                         ; BIOS $0041
    call NGN_TEXT_CLS
    ld hl, TEXT_HELLO_WORLD
    call NGN_TEXT_PRINT
    call ENASCR                         ; BIOS $0044

    ; Main wait loop (until any key is newly pressed)
    @@LOOP:
        call NGN_KEYBOARD_READ

        ld a, [NGN_KEY_ANY]
        and NGN_KEY_STATE_PRESS         ; Check newly pressed bit (Bit 1)
        jr nz, FUNCTION_EXIT

        call NGN_SYSTEM_WAIT_VSYNC      ; Synchronize safely to VDP VBLANK
        jr @@LOOP



; ------------------------------------------------------------------------------
; FUNCTION_EXIT
; ------------------------------------------------------------------------------
; Purpose:
;   Displays the reboot message, restores the original BIOS H.TIMI hook, and
;   performs a cold reset via BIOS CHKRAM ($0000).
;
; Input:
;   None
;
; Output:
;   Does not return (resets MSX).
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

FUNCTION_EXIT:

    call DISSCR                         ; BIOS $0041
    call NGN_TEXT_CLS

    ld hl, $0F0B                        ; 1-based cursor coordinates: X=15, Y=11
    call NGN_TEXT_POSITION
    ld hl, TEXT_RESTART
    call NGN_TEXT_PRINT

    call ENASCR                         ; BIOS $0044

    ; Restore original H.TIMI hook and reset the MSX
    call NGN_SYSTEM_VSYNC_HOOK_OFF
    jp CHKRAM                           ; BIOS $0000



;*******************************************************************************
; End of File
;*******************************************************************************
MAIN_EOF:
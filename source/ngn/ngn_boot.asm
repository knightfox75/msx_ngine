;*******************************************************************************
;
;   N'gine for MSX (Z80 Assembly)
;   Version 1.0.2
;
;   (C) 2027 Cesar Rincon "NightFox"
;   https://nightfoxandco.com
;   contact@nightfoxandco.com
;
;   Licensed under the MIT License
;   Compile with asMSX 1.2 or higher (https://github.com/Fubukimaru/asMSX)
;
;   Module: Program Entry & ROM Cartridge Slot/Stack Bootstrap
;
;   IMPORTANT: This file MUST be included in Page 1 ($4000-$7FFF) before user
;              code and data in ROM builds, since Page 2 ($8000-$BFFF) is not
;              mapped to the cartridge until PROGRAM_POST_BOOT executes.
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; PROGRAM_START_ADDRESS
; ------------------------------------------------------------------------------
; Purpose:
;   Primary entry point referenced by .START.
;   - For ROM targets: prevents duplicate execution on mirrored cartridges,
;     detects the cartridge Page 1 Slot ID (ExxxSSPP), installs an inter-slot
;     trampoline on H.STKE ($FEDA), and returns control to the BIOS so system
;     RAM/HIMEM initialization completes before launching the game.
;   - For BASIC binary/cassette targets: jumps directly to FUNCTION_MAIN.
;
; Input:
;   None (called by MSX BIOS INIT or BASIC BLOAD ,R)
;
; Output:
;   Does not return to caller in BASIC targets; returns to BIOS INIT in ROM
;   builds after hooking H.STKE.
;
; Modifies:
;   AF, BC, DE, HL (ROM path); none beyond target routine (BASIC path)
; ------------------------------------------------------------------------------

PROGRAM_START_ADDRESS:

    IF (OUTPUT_FORMAT == OUTPUT_FORMAT_ROM)
        ; Guard against double INIT calls on 16KB/32KB mirrored ROM slots
        ld a, [NGN_SYS_H_STKE]
        cp $F7                              ; Check for RST $30 opcode
        jr nz, @@INSTALL_HSTKE
        ld hl, [NGN_SYS_H_STKE + 2]         ; Read installed target address
        ld de, PROGRAM_POST_BOOT
        or a
        sbc hl, de
        ret z                               ; Already hooked; skip duplicate init

        ; Detect cartridge Page 1 Slot ID (ExxxSSPP) via RSLREG, EXPTBL, SLTTBL
        @@INSTALL_HSTKE:
        call RSLREG                         ; BIOS $0138: A = primary slot register ($A8)
        rrca                                ; Move Page 1 slot bits (3-2) to bits (1-0)
        rrca
        and $03                             ; C = primary slot (0-3)
        ld c, a
        ld b, 0
        ld hl, NGN_SYS_EXPTBL               ; $FCC1
        add hl, bc
        ld a, [hl]
        and $80                             ; Check bit 7 (expanded slot flag)
        jr z, @@SLOT_ID_READY               ; Non-expanded: Slot ID = 000000PP

        or c                                ; Expanded: set bit 7 -> 100000PP
        ld c, a
        inc hl
        inc hl
        inc hl
        inc hl                              ; Advance to NGN_SYS_SLTTBL ($FCC5 + primary)
        ld a, [hl]
        and $0C                             ; Isolate Page 1 secondary slot bits (3-2)
        or c                                ; Combine into ExxxSSPP
        ld c, a

        @@SLOT_ID_READY:
        ld a, c

        ; Install 5-byte H.STKE ($FEDA) inter-slot trampoline and return to BIOS
        di
        ld hl, NGN_SYS_H_STKE
        ld [hl], $F7                        ; RST $30 (inter-slot call)
        inc hl
        ld [hl], a                          ; Cartridge Slot ID ($FEDB)
        inc hl
        ld de, PROGRAM_POST_BOOT
        ld [hl], e                          ; Target LSB ($FEDC)
        inc hl
        ld [hl], d                          ; Target MSB ($FEDD)
        inc hl
        ld [hl], $C9                        ; RET ($FEDE)
        ei
        ret                                 ; Return to BIOS cartridge scan

    ELSE
        jp FUNCTION_MAIN
    ENDIF



; ------------------------------------------------------------------------------
; PROGRAM_POST_BOOT (ROM builds only)
; ------------------------------------------------------------------------------
; Purpose:
;   Executed by the MSX BIOS via H.STKE once system boot is complete.
;   Restores H.STKE to clean RET ($C9) opcodes, relocates SP from the BIOS
;   boot stack ($C200, which collides with N'gine Page 3 variables) to HIMEM,
;   maps Page 2 ($8000-$BFFF) to the cartridge slot, and jumps to FUNCTION_MAIN.
;
; Input:
;   H.STKE + 1 ($FEDB) contains the cartridge Slot ID (ExxxSSPP).
;
; Output:
;   Transfers execution permanently to FUNCTION_MAIN.
;
; Modifies:
;   AF, BC, DE, HL, SP
; ------------------------------------------------------------------------------

    IF (OUTPUT_FORMAT == OUTPUT_FORMAT_ROM)
    PROGRAM_POST_BOOT:

        di
        ld a, [NGN_SYS_H_STKE + 1]          ; Preserve Cartridge Slot ID ($FEDB)
        ld b, a

        ; Restore all 5 bytes of H.STKE to RET ($C9)
        ld hl, NGN_SYS_H_STKE
        ld c, 5
        ld a, $C9
        @@CLEAR_HSTKE:
            ld [hl], a
            inc hl
            dec c
            jr nz, @@CLEAR_HSTKE

        ; Move stack pointer to HIMEM (far above $C000-$C8F4 N'gine work area)
        ld hl, [NGN_SYS_HIMEM]              ; $FC4A
        ld sp, hl

        ; Map Page 2 ($8000-$BFFF) to the same slot as Page 1
        ld a, b
        ld h, $80                           ; Page 2 base high byte
        call ENASLT                         ; BIOS $0024
        ei

        jp FUNCTION_MAIN
    ENDIF



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_BOOT_EOF:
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
;   Module: System Timing, Safe VSYNC Hook, and PRNG
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; NGN_WAIT_FOR_START_UP_INTERRUPTS
; ------------------------------------------------------------------------------
; Purpose:
;   Waits for 120 VDP interrupts (~2.0s at 60Hz, ~2.4s at 50Hz) using HALT.
;   Used during BASIC/disk startup so floppy drive motors finish spinning down
;   before the main program takes full control of the machine.
;
; Input:
;   None
;
; Output:
;   None
;
; Modifies:
;   AF, B
;
; Notes:
;   - Enables interrupts (EI) before entering the wait loop.
; ------------------------------------------------------------------------------

NGN_WAIT_FOR_START_UP_INTERRUPTS:

    ei
    ld b, 120                           ; 120 interrupts (~2s NTSC / ~2.4s PAL)
    @@LOOP:
        halt
        djnz @@LOOP

    ret



; ------------------------------------------------------------------------------
; NGN_SYSTEM_VSYNC_HOOK_ON
; ------------------------------------------------------------------------------
; Purpose:
;   Installs a non-destructive VSYNC flag handler chained onto H.TIMI ($FD9F).
;   Because the MSX BIOS only invokes H.TIMI after confirming a VDP VBLANK
;   interrupt, this avoids reading VDP status S#0 inside H.KEYI ($FD9A), which
;   would otherwise clear the VSYNC bit and break JIFFY, timers, and BIOS hooks.
;   Preserves the original 5-byte H.TIMI hook so existing drivers/music
;   routines continue running.
;
; Input:
;   None
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Requires NGN_H_TIMI_ACTIVE = 0 on first call (initialized by NGN_START).
;   - Idempotent: safely returns if the hook is already active.
;   - Leaves interrupts enabled (EI).
; ------------------------------------------------------------------------------

NGN_SYSTEM_VSYNC_HOOK_ON:

    ld a, [NGN_H_TIMI_ACTIVE]
    or a
    ret nz                              ; Already installed; do not overwrite backup

    di

    ; Back up original 5-byte H.TIMI ($FD9F) hook
    ld hl, NGN_SYS_H_TIMI
    ld de, NGN_H_TIMI_BACKUP
    ld bc, 5
    ldir

    ; Install JP NGN_SYSTEM_VSYNC_ISR at H.TIMI
    ld hl, NGN_SYS_H_TIMI
    ld [hl], $C3                        ; JP opcode
    inc hl
    ld de, NGN_SYSTEM_VSYNC_ISR
    ld [hl], e                          ; ISR LSB
    inc hl
    ld [hl], d                          ; ISR MSB
    inc hl
    ld [hl], $C9                        ; Clean trailing hook bytes with RET
    inc hl
    ld [hl], $C9

    xor a
    ld [NGN_VSYNC_FLAG], a              ; Clear pending VSYNC flag
    inc a
    ld [NGN_H_TIMI_ACTIVE], a           ; Mark hook as active (1)

    ei
    ret



; ------------------------------------------------------------------------------
; NGN_SYSTEM_VSYNC_HOOK_OFF
; ------------------------------------------------------------------------------
; Purpose:
;   Uninstalls the N'gine VSYNC handler and restores the original 5-byte
;   H.TIMI ($FD9F) hook backed up by NGN_SYSTEM_VSYNC_HOOK_ON.
;
; Input:
;   None
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Safe no-op if the hook is not currently active.
;   - Leaves interrupts enabled (EI).
; ------------------------------------------------------------------------------

NGN_SYSTEM_VSYNC_HOOK_OFF:

    ld a, [NGN_H_TIMI_ACTIVE]
    or a
    ret z                               ; Not active; nothing to restore

    di

    ; Restore original 5-byte H.TIMI ($FD9F) hook
    ld hl, NGN_H_TIMI_BACKUP
    ld de, NGN_SYS_H_TIMI
    ld bc, 5
    ldir

    xor a
    ld [NGN_H_TIMI_ACTIVE], a           ; Mark hook as inactive (0)
    ld [NGN_VSYNC_FLAG], a

    ei
    ret



; ------------------------------------------------------------------------------
; NGN_SYSTEM_VSYNC_ISR (Internal Interrupt Hook Target)
; ------------------------------------------------------------------------------
; Purpose:
;   Called by the MSX BIOS through H.TIMI on every confirmed VDP VBLANK.
;   Sets NGN_VSYNC_FLAG to 1 while preserving all CPU registers, then chains
;   directly to the original backed-up H.TIMI hook.
;
; Input:
;   Called inside BIOS interrupt service routine (interrupts disabled).
;
; Output:
;   NGN_VSYNC_FLAG = 1
;
; Modifies:
;   None directly (all registers preserved before chaining to backup hook).
; ------------------------------------------------------------------------------

NGN_SYSTEM_VSYNC_ISR:

    push af
    ld a, 1
    ld [NGN_VSYNC_FLAG], a
    pop af
    jp NGN_H_TIMI_BACKUP                ; Chain to original H.TIMI code



; ------------------------------------------------------------------------------
; NGN_SYSTEM_WAIT_VSYNC
; ------------------------------------------------------------------------------
; Purpose:
;   Synchronizes execution cleanly to the next VDP vertical blank (VBLANK).
;   When the H.TIMI hook is active, spurious non-VDP interrupts (e.g. external
;   hardware IRQs) that wake HALT are ignored until NGN_VSYNC_FLAG is set.
;   Falls back to a single EI + HALT if the hook is inactive.
;
; Input:
;   None
;
; Output:
;   NGN_VSYNC_FLAG cleared after VSYNC synchronization.
;
; Modifies:
;   AF
; ------------------------------------------------------------------------------

NGN_SYSTEM_WAIT_VSYNC:

    ld a, [NGN_H_TIMI_ACTIVE]
    or a
    jr z, @@FALLBACK_HALT               ; Safe fallback if hook is disabled

    di                                  ; Clear flag atomically before EI + HALT
    xor a
    ld [NGN_VSYNC_FLAG], a
    ei
    @@WAIT_LOOP:
        halt
        ld a, [NGN_VSYNC_FLAG]
        or a
        jr z, @@WAIT_LOOP
    ret

    @@FALLBACK_HALT:
    ei
    halt
    ret



; ------------------------------------------------------------------------------
; NGN_SYSTEM_RANDOM_NUMBER
; ------------------------------------------------------------------------------
; Purpose:
;   Generates a pseudo-random 8-bit unsigned integer (0-255) using a
;   full-period 8-bit Linear Congruential Generator (seed = seed * 5 + 17)
;   paired with a bijective upper-to-lower nibble whitening step.
;
; Input:
;   None (reads and updates NGN_RANDOM_SEED)
;
; Output:
;   A = Generated pseudo-random byte (0-255)
;
; Modifies:
;   AF, B
;
; Notes:
;   - Cycles through all 256 unique byte values before repeating.
;   - NGN_RANDOM_SEED can be seeded manually or mixed with frame/input entropy
;     before gameplay starts.
; ------------------------------------------------------------------------------

NGN_SYSTEM_RANDOM_NUMBER:

    ld a, [NGN_RANDOM_SEED]
    ld b, a
    add a, a                            ; A = seed * 2
    add a, a                            ; A = seed * 4
    add a, b                            ; A = seed * 5
    add a, 17                           ; A = seed * 5 + 17 (full 256-state period)
    ld [NGN_RANDOM_SEED], a

    ld b, a                             ; Apply bijective nibble whitening (x ^ (x >> 4))
    srl a
    srl a
    srl a
    srl a
    xor b

    ret



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_SYSTEM_EOF:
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
;   Module: ZX0 Decompressor (Standard 68-byte routine by Einar Saukas)
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; NGN_ZX0_DECOMPRESS
; ------------------------------------------------------------------------------
; Purpose:
;   Decompresses a forward ZX0-compressed data stream from ROM or RAM into a
;   writable RAM destination buffer.
;
; Input:
;   HL = Source address of ZX0-compressed data
;   DE = Destination address in writable RAM
;
; Output:
;   HL = Address immediately after the compressed input stream
;   DE = Address immediately after the decompressed output data
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Uses up to 4 bytes of stack space during execution.
;   - Destination buffer must reside in RAM (cannot target VRAM directly) and
;     must not overlap with unread compressed input bytes.
; ------------------------------------------------------------------------------

NGN_ZX0_DECOMPRESS:

    ld bc, $FFFF                        ; Initialize default offset (-1)
    push bc
    inc bc                              ; BC = 0
    ld a, $80                           ; Initialize bit-stream sentinel

@@LITERALS:
    call @@ELIAS                        ; Obtain literal run length
    ldir                                ; Copy literal bytes to destination
    add a, a                            ; Next token: copy from last or new offset?
    jr c, @@NEW_OFFSET
    call @@ELIAS                        ; Obtain match copy length

@@COPY:
    ex [sp], hl                         ; Preserve source pointer; HL = negative offset
    push hl                             ; Preserve offset on stack
    add hl, de                          ; HL = destination - offset
    ldir                                ; Copy matched bytes
    pop hl                              ; Restore offset
    ex [sp], hl                         ; Restore source pointer; keep offset on stack
    add a, a                            ; Next token: literals or new offset?
    jr nc, @@LITERALS

@@NEW_OFFSET:
    pop bc                              ; Discard previous offset
    ld c, $FE                           ; Prepare negative offset high byte
    call @@ELIAS_LOOP
    inc c
    ret z                               ; End-of-stream marker reached
    ld b, c
    ld c, [hl]                          ; Fetch offset LSB
    inc hl
    rr b                                ; Last offset bit becomes first length bit
    rr c
    push bc                             ; Save new negative offset
    ld bc, 1                            ; Base match length = 1
    call nc, @@ELIAS_BACKTRACK
    inc bc                              ; Adjust match length (+1)
    jr @@COPY

@@ELIAS:
    inc c                               ; Interlaced Elias gamma decoding

@@ELIAS_LOOP:
    add a, a
    jr nz, @@ELIAS_SKIP
    ld a, [hl]                          ; Fetch next 8 bits from input stream
    inc hl
    rla                                 ; Shift MSB out and sentinel into bit 0

@@ELIAS_SKIP:
    ret c

@@ELIAS_BACKTRACK:
    add a, a
    rl c
    rl b
    jr @@ELIAS_LOOP



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_ZX0_EOF:
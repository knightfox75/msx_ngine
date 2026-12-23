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
;   Module: Packed BCD Math Routines
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; NGN_BCD_ADD
; ------------------------------------------------------------------------------
; Purpose:
;   Adds two 3-byte little-endian packed BCD numbers (range 0 to 999,999)
;   and stores the result back into the destination buffer at [DE].
;   Adapted from ChibiAkumas Z80 BCD arithmetic reference.
;
; Input:
;   DE = Pointer to 3-byte packed BCD base value / destination (little-endian:
;        byte 0 = tens/units, byte 1 = thousands/hundreds, byte 2 = 100k/10k)
;   HL = Pointer to 3-byte packed BCD addend (little-endian)
;
; Output:
;   [DE..DE+2] = Updated 3-byte packed BCD sum
;   DE         = Original DE + 3
;   HL         = Original HL + 3
;   CF (Carry) = Set if sum exceeded 999,999 (BCD overflow), clear otherwise
;
; Modifies:
;   AF, B, DE, HL
;
; Notes:
;   - When passing values to NGN_TEXT_PRINT_BCD, keep values within 0-99,999
;     so the upper nibble of byte 2 remains free for sign/zero-padding flags.
; ------------------------------------------------------------------------------

NGN_BCD_ADD:

    ld b, 3                             ; 3 bytes = 6 packed BCD digits
    or a                                ; Clear Carry flag before first byte

    @@BCD_ADD_LOOP:
        ld a, [de]                      ; Fetch base BCD byte
        adc [hl]                        ; Add addend byte + previous carry
        daa                             ; Decimal adjust accumulator to BCD
        ld [de], a                      ; Store updated BCD byte
        inc de                          ; Advance destination pointer
        inc hl                          ; Advance addend pointer
        djnz @@BCD_ADD_LOOP

    ret



; ------------------------------------------------------------------------------
; NGN_BCD_SUB
; ------------------------------------------------------------------------------
; Purpose:
;   Subtracts a 3-byte little-endian packed BCD subtrahend [HL] from a
;   3-byte packed BCD base value [DE] (range 0 to 999,999) and stores the
;   result back into [DE].
;   Adapted from ChibiAkumas Z80 BCD arithmetic reference.
;
; Input:
;   DE = Pointer to 3-byte packed BCD minuend / destination (little-endian)
;   HL = Pointer to 3-byte packed BCD subtrahend (little-endian)
;
; Output:
;   [DE..DE+2] = Updated 3-byte packed BCD difference
;   DE         = Original DE + 3
;   HL         = Original HL + 3
;   CF (Carry) = Set if subtrahend > minuend (BCD borrow/underflow), clear otherwise
;
; Modifies:
;   AF, B, DE, HL
;
; Notes:
;   - When passing values to NGN_TEXT_PRINT_BCD, keep values within 0-99,999
;     so the upper nibble of byte 2 remains free for sign/zero-padding flags.
; ------------------------------------------------------------------------------

NGN_BCD_SUB:

    ld b, 3                             ; 3 bytes = 6 packed BCD digits
    or a                                ; Clear Carry flag before first byte

    @@BCD_SUB_LOOP:
        ld a, [de]                      ; Fetch base BCD byte
        sbc [hl]                        ; Subtract subtrahend byte + previous borrow
        daa                             ; Decimal adjust accumulator to BCD
        ld [de], a                      ; Store updated BCD byte
        inc de                          ; Advance destination pointer
        inc hl                          ; Advance subtrahend pointer
        djnz @@BCD_SUB_LOOP

    ret



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_MATH_EOF:
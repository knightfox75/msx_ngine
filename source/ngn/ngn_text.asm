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
;   Module: Text Output, BCD/Integer Formatting & Cursor Control
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; NGN_TEXT_PRINT
; ------------------------------------------------------------------------------
; Purpose:
;   Prints a null-terminated ($00) ASCII string at the current cursor position
;   using MSX BIOS CHPUT.
;
; Input:
;   HL = Pointer to null-terminated string
;
; Output:
;   HL = Points to the terminating $00 byte
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

NGN_TEXT_PRINT:

    @@WRITE_TEXT:
        ld a, [hl]                      ; Read next character
        or a                            ; End of string ($00)?
        ret z
        call CHPUT                      ; BIOS $00A2: print character in A
        inc hl
        jr @@WRITE_TEXT



; ------------------------------------------------------------------------------
; NGN_TEXT_PRINT_BCD
; ------------------------------------------------------------------------------
; Purpose:
;   Prints a 5-digit packed BCD number (0 to 99,999) with optional negative
;   sign and configurable zero-padding width (right-aligned padding).
;
; Input:
;   Packed BCD + format flags across B, C, D:
;     B [Bit 7]   : Sign flag (1 = print leading '-', 0 = none)
;     B [Bits 6-4]: Minimum digits / zero-padding width (0-5; 0 behaves as 1)
;     B [Bits 3-0]: Ten-thousands digit (0-9)
;     C [Bits 7-4]: Thousands digit     (0-9)
;     C [Bits 3-0]: Hundreds digit      (0-9)
;     D [Bits 7-4]: Tens digit          (0-9)
;     D [Bits 3-0]: Units digit         (0-9)
;
; Output:
;   None (prints formatted number via BIOS CHPUT)
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Does NOT touch NGN_RAM_BUFFER or NGN_TEMP_VAR.
;   - Examples:
;       B=$00, C=$00, D=$00 -> "0"
;       B=$50, C=$00, D=$42 -> "00042"
;       B=$80, C=$01, D=$05 -> "-105"
; ------------------------------------------------------------------------------

NGN_TEXT_PRINT_BCD:

    ; Print minus sign if Bit 7 of B is set
    bit 7, b
    jr z, @@NO_SIGN
    ld a, '-'                           ; ASCII $2D
    call @@PRINT_CHAR

    @@NO_SIGN:
    ; Extract minimum printed width (Bits 6-4 of B, clamped to 1..5)
    ld a, b
    rrca
    rrca
    rrca
    rrca
    and $07                             ; Isolate bits 6-4 (0..7)
    cp 6
    jr c, @@WIDTH_OK
    ld a, 5                             ; Clamp values > 5 to 5
    @@WIDTH_OK:
    or a
    jr nz, @@WIDTH_READY
    inc a                               ; Width 0 -> 1 (always print units digit)
    @@WIDTH_READY:
    ld l, a                             ; L = minimum digit position to print (1..5)
    ld h, 5                             ; H = current digit position (5 down to 1)

    ; Digit 5 (10,000): Low nibble of B
    ld a, b
    call @@PRINT_NIBBLE

    ; Digit 4 (1,000): High nibble of C
    ld a, c
    call @@PRINT_HI_NIBBLE

    ; Digit 3 (100): Low nibble of C
    ld a, c
    call @@PRINT_NIBBLE

    ; Digit 2 (10): High nibble of D
    ld a, d
    call @@PRINT_HI_NIBBLE

    ; Digit 1 (1): Low nibble of D
    ld a, d
    jr @@PRINT_NIBBLE                   ; Tail call for final units digit


    @@PRINT_HI_NIBBLE:
        rrca
        rrca
        rrca
        rrca

    @@PRINT_NIBBLE:
        and $0F                         ; Isolate BCD digit (0..9)
        jr nz, @@FORCE_PRINT            ; Non-zero digit forces all remaining digits
        ld a, l                         ; Compare min width (L) vs current position (H)
        cp h
        jr c, @@SKIP_DIGIT              ; Skip leading zero while H > L
        xor a                           ; Digit = 0
        jr @@DO_PRINT

    @@FORCE_PRINT:
        ld l, 5                         ; Print all subsequent digits (including zeros)

    @@DO_PRINT:
        add a, '0'                      ; Convert 0..9 to ASCII '0'..'9'
        call @@PRINT_CHAR

    @@SKIP_DIGIT:
        dec h                           ; Move to next position toward units
        ret

    @@PRINT_CHAR:
        push bc
        push de
        push hl
        call CHPUT                      ; BIOS $00A2: print character in A
        pop hl
        pop de
        pop bc
        ret



; ------------------------------------------------------------------------------
; NGN_TEXT_PRINT_INTEGER
; ------------------------------------------------------------------------------
; Purpose:
;   Converts an unsigned 16-bit integer (0 to 65,535) in BC to packed BCD
;   using Double Dabble (Z80 ADC + DAA shift algorithm) and prints it via
;   NGN_TEXT_PRINT_BCD without leading zeros.
;
; Input:
;   BC = Unsigned 16-bit integer ($0000-$FFFF)
;
; Output:
;   None (prints decimal representation via BIOS CHPUT)
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Uses NGN_TEMP_VAR[0..2] (3 bytes) as scratchpad.
; ------------------------------------------------------------------------------

NGN_TEXT_PRINT_INTEGER:

    ; Clear 3-byte BCD accumulator in NGN_TEMP_VAR[0..2]
    xor a
    ld hl, NGN_TEMP_VAR
    ld [hl], a
    inc hl
    ld [hl], a
    inc hl
    ld [hl], a

    ; Shift all 16 bits from BC into the 3-byte BCD accumulator
    ld d, 16
    @@BIT_LOOP:
        sla c                           ; Shift MSB of BC into Carry flag
        rl b

        ld hl, NGN_TEMP_VAR
        ld e, 3                         ; 3 packed BCD bytes (6 digits max)
        @@BCD_SHIFT:
            ld a, [hl]
            adc a, a                    ; Multiply BCD byte by 2 + incoming Carry
            daa                         ; Decimal adjust (propagates BCD carry to CF)
            ld [hl], a
            inc hl                      ; Preserves CF
            dec e                       ; Preserves CF
            jr nz, @@BCD_SHIFT

        dec d
        jr nz, @@BIT_LOOP

    ; Load 5-digit BCD result into B, C, D and print
    ld a, [NGN_TEMP_VAR]
    ld d, a                             ; Tens / Units
    ld a, [NGN_TEMP_VAR + 1]
    ld c, a                             ; Thousands / Hundreds
    ld a, [NGN_TEMP_VAR + 2]
    and $0F                             ; Ten-thousands (unsigned, no padding)
    ld b, a

    jp NGN_TEXT_PRINT_BCD



; ------------------------------------------------------------------------------
; NGN_TEXT_POSITION
; ------------------------------------------------------------------------------
; Purpose:
;   Moves the BIOS text cursor to the specified 1-based screen coordinates.
;
; Input:
;   H = Cursor X column (1-based: 1-40/80 in SCREEN 0, 1-32 in SCREEN 1)
;   L = Cursor Y row    (1-based: 1-24)
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

NGN_TEXT_POSITION:

    jp POSIT                            ; BIOS $00C6: set cursor position & return



; ------------------------------------------------------------------------------
; NGN_TEXT_CLS
; ------------------------------------------------------------------------------
; Purpose:
;   Clears the active screen via MSX BIOS CLS.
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
;   - BIOS CLS requires Zero flag (Z=1) set upon entry (satisfied by XOR A).
; ------------------------------------------------------------------------------

NGN_TEXT_CLS:

    xor a                               ; Set Z=1 required by BIOS CLS
    jp CLS                              ; BIOS $00C3: clear screen & return



; ------------------------------------------------------------------------------
; NGN_TEXT_COLOR
; ------------------------------------------------------------------------------
; Purpose:
;   Sets foreground and background text colors and applies them via CHGCLR.
;
; Input:
;   B = Foreground color (0-15)
;   C = Background color (0-15)
;
; Output:
;   Updates FORCLR ($F3E9) and BAKCLR ($F3EA) and refreshes VDP colors.
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

NGN_TEXT_COLOR:

    ld hl, NGN_COLOR_ADDR
    ld [hl], b                          ; FORCLR ($F3E9)
    inc hl
    ld [hl], c                          ; BAKCLR ($F3EA)
    jp CHGCLR                           ; BIOS $0062: apply colors & return



; ------------------------------------------------------------------------------
; NGN_TEXT_WIDTH
; ------------------------------------------------------------------------------
; Purpose:
;   Sets the SCREEN 0 column width in BIOS variable LINL40 ($F3AE).
;
; Input:
;   A = Column width (1-40 on MSX1, 1-80 on MSX2+)
;
; Output:
;   None
;
; Modifies:
;   None
;
; Notes:
;   - Takes effect on the next NGN_SCREEN_SET_MODE_0 or BIOS INITXT call.
; ------------------------------------------------------------------------------

NGN_TEXT_WIDTH:

    ld [NGN_SYS_LINL40], a
    ret



; ------------------------------------------------------------------------------
; NGN_TEXT_WIDTH_32
; ------------------------------------------------------------------------------
; Purpose:
;   Sets the SCREEN 1 column width in BIOS variable LINL32 ($F3AF).
;
; Input:
;   A = Column width (1-32)
;
; Output:
;   None
;
; Modifies:
;   None
;
; Notes:
;   - Takes effect on the next NGN_SCREEN_SET_MODE_1 or BIOS INIT32 call.
; ------------------------------------------------------------------------------

NGN_TEXT_WIDTH_32:

    ld [NGN_SYS_LINL32], a
    ret



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_TEXT_EOF:
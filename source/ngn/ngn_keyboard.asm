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
;   Module: MSX Keyboard Matrix Scanner
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; NGN_KEYBOARD_READ
; ------------------------------------------------------------------------------
; Purpose:
;   Scans all 11 rows (88 keys) of the MSX keyboard matrix via PPI ports
;   $AA/$A9, updates each key variable (NGN_KEY_0 through NGN_KEY_NUM_PERIOD)
;   plus the aggregate NGN_KEY_ANY flag with 4-bit edge/held state machines,
;   and clears the BIOS keyboard buffer via KILBUF.
;
; Input:
;   None
;
; Output:
;   Updates all 89 NGN_KEY_* state bytes in RAM:
;     Bit 0 (NGN_KEY_STATE_HELD)  : Key is currently held
;     Bit 1 (NGN_KEY_STATE_PRESS) : Key was newly pressed this frame
;     Bit 2 (NGN_KEY_STATE_UP)    : Key was newly released this frame
;     Bit 3 (NGN_KEY_STATE_LAST)  : Internal previous-frame state
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Reads each matrix row once (11 port reads total instead of 88) and only
;     disables interrupts briefly around each PPI row select/read pair.
;   - Preserves bits 4-7 of PPI Port C ($AA) (cassette motor, CAPS LED, click).
;   - Leaves interrupts enabled (EI).
; ------------------------------------------------------------------------------

NGN_KEYBOARD_READ:

    ld hl, NGN_KEY_0                    ; Pointer to first matrix key variable
    ld d, $00                           ; Aggregate NGN_KEY_ANY flag ($00 = none)
    ld b, 0                             ; Row index (0-10)

    @@ROW_LOOP:
        ; Select row B and read all 8 column bits atomically
        di
        in a, [NGN_PORT_PPI_CTRL]       ; Read PPI Port C ($AA)
        and $F0                         ; Preserve bits 4-7 (motor, CAPS LED, click)
        or b                            ; Select row 0-10 in bits 0-3
        out [NGN_PORT_PPI_CTRL], a
        ld c, 8                         ; 8 keys per row (also adds PPI settling time)
        in a, [NGN_PORT_PPI_KBD_IN]     ; Read PPI Port B ($A9), active-low bits 0-7
        ei

        cp $FF                          ; Any key pressed in this row?
        jr z, @@EMPTY_ROW_LOOP

        ld e, a                         ; E = raw row byte
        ld d, $FF                       ; Mark NGN_KEY_ANY as active

        @@BIT_LOOP:
            rrc e                       ; Shift bit 0 into Carry (0 = pressed, 1 = released)
            jr nc, @@KEY_HELD

            ; Key is released
            ld a, [hl]
            and NGN_KEY_STATE_LAST
            jr z, @@KEY_IDLE
            ld [hl], NGN_INPUT_RELEASED ; Transitioned held -> released (0100b)
            jr @@NEXT_BIT

            @@KEY_IDLE:
            ld [hl], NGN_INPUT_IDLE     ; Remained released (0000b)
            jr @@NEXT_BIT

            ; Key is pressed
            @@KEY_HELD:
            ld a, [hl]
            and NGN_KEY_STATE_LAST
            jr z, @@KEY_PRESS
            ld [hl], NGN_INPUT_HELD     ; Remained held (1001b)
            jr @@NEXT_BIT

            @@KEY_PRESS:
            ld [hl], NGN_INPUT_PRESSED  ; Newly pressed this frame (1011b)

            @@NEXT_BIT:
            inc hl                      ; Advance to next key variable
            dec c
            jr nz, @@BIT_LOOP
        jr @@NEXT_ROW

        ; Fast-path for rows with no active keys (still clears HELD/RELEASED states)
        @@EMPTY_ROW_LOOP:
            ld a, [hl]
            or a                        ; Already NGN_INPUT_IDLE ($00)?
            jr z, @@EMPTY_NEXT
            and NGN_KEY_STATE_LAST
            jr z, @@EMPTY_IDLE
            ld [hl], NGN_INPUT_RELEASED ; Transitioned held -> released (0100b)
            jr @@EMPTY_NEXT

            @@EMPTY_IDLE:
            ld [hl], NGN_INPUT_IDLE     ; Transitioned released -> idle (0000b)

            @@EMPTY_NEXT:
            inc hl
            dec c
            jr nz, @@EMPTY_ROW_LOOP

        @@NEXT_ROW:
        inc b                           ; Next keyboard row
        ld a, b
        cp NGN_KBD_ROWS                 ; Finished all 11 rows?
        jr nz, @@ROW_LOOP

    ; Update NGN_KEY_ANY and flush BIOS keyboard buffer
    call @@UPDATE_KEY_ANY
    jp KILBUF                           ; BIOS $0156: clear key buffer & return



; ------------------------------------------------------------------------------
; @@UPDATE_KEY_ANY (Internal Helper)
; ------------------------------------------------------------------------------
; Purpose:
;   Updates the 4-bit state machine for NGN_KEY_ANY based on D.
;
; Input:
;   D = $00 if no key is pressed, $FF if at least one key is pressed
;
; Modifies:
;   AF, HL
; ------------------------------------------------------------------------------

@@UPDATE_KEY_ANY:

    ld hl, NGN_KEY_ANY
    ld a, d
    or a
    jr nz, @@ANY_HELD

    ; No key pressed
    ld a, [hl]
    and NGN_KEY_STATE_LAST
    jr z, @@ANY_IDLE
    ld [hl], NGN_INPUT_RELEASED
    ret

    @@ANY_IDLE:
    ld [hl], NGN_INPUT_IDLE
    ret

    ; At least one key pressed
    @@ANY_HELD:
    ld a, [hl]
    and NGN_KEY_STATE_LAST
    jr z, @@ANY_PRESS
    ld [hl], NGN_INPUT_HELD
    ret

    @@ANY_PRESS:
    ld [hl], NGN_INPUT_PRESSED
    ret



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_KEYBOARD_EOF:
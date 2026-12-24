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
;   Module: Hardware Sprite Management (MSX1 / SCREEN 1-3)
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; NGN_SPRITE_MODE_8x8 / 8x8_D / 16x16 / 16x16_D
; ------------------------------------------------------------------------------
; Purpose:
;   Configures hardware sprite size and magnification bits (Bits 1-0) in
;   VDP Register 1 via BIOS WRTVDP:
;     - NGN_SPRITE_MODE_8x8     : 8x8 pixels, normal size (1x)
;     - NGN_SPRITE_MODE_8x8_D   : 8x8 pixels, magnified (2x -> 16x16 on screen)
;     - NGN_SPRITE_MODE_16x16   : 16x16 pixels, normal size (1x)
;     - NGN_SPRITE_MODE_16x16_D : 16x16 pixels, magnified (2x -> 32x32 on screen)
;
; Input:
;   None
;
; Output:
;   Updates VDP R1 and its BIOS shadow mirror NGN_VDPR1 ($F3E0).
;
; Modifies:
;   AF, BC
;
; Notes:
;   - Call AFTER NGN_SCREEN_SET_MODE_*, as BIOS mode init resets R1 to 8x8.
;   - Leaves interrupts enabled (EI).
; ------------------------------------------------------------------------------

NGN_SPRITE_MODE_8x8:
    ld a, [NGN_VDPR1]
    and $FC                             ; Clear SI (bit 1) and MAG (bit 0) -> xxxxxx00b
    jr NGN_SPRITE_INTERNAL_SET_R1

NGN_SPRITE_MODE_8x8_D:
    ld a, [NGN_VDPR1]
    and $FC
    or $01                              ; 8x8 magnified -> xxxxxx01b
    jr NGN_SPRITE_INTERNAL_SET_R1

NGN_SPRITE_MODE_16x16:
    ld a, [NGN_VDPR1]
    and $FC
    or $02                              ; 16x16 normal -> xxxxxx10b
    jr NGN_SPRITE_INTERNAL_SET_R1

NGN_SPRITE_MODE_16x16_D:
    ld a, [NGN_VDPR1]
    or $03                              ; 16x16 magnified -> xxxxxx11b

NGN_SPRITE_INTERNAL_SET_R1:
    di
    ld b, a                             ; B = new VDP Register 1 byte
    ld c, $01                           ; C = VDP Register 1 index
    call WRTVDP                         ; BIOS $0047: write register & update shadow
    ei
    ret



; ------------------------------------------------------------------------------
; NGN_SPRITE_RESET
; ------------------------------------------------------------------------------
; Purpose:
;   Clears all 32 hardware sprites in VRAM using BIOS CLRSPR and mirrors the
;   cleared 128-byte attribute table back into the RAM shadow buffer
;   (NGN_SPRITE_00..NGN_SPRITE_31).
;
; Input:
;   None
;
; Output:
;   Both VRAM NGN_SPRATR ($1B00) and RAM NGN_SPRITE_00..31 are reset.
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Must be called in a graphic mode (SCREEN 1, 2, or 3); BIOS CLRSPR is a
;     no-op while the VDP is in SCREEN 0.
;   - BIOS CLRSPR also clears NGN_SPRTBL ($3800) pattern data to zero and sets
;     all sprite Y coordinates to 209 ($D1) (unlike NGN_SPRITE_HIDE, which uses
;     NGN_SPRITE_OFFSCREEN_Y = $E0). Call before loading sprite patterns.
; ------------------------------------------------------------------------------

NGN_SPRITE_RESET:

    call CLRSPR                         ; BIOS $0069: clear VRAM sprite attributes
    ld hl, NGN_SPRATR                   ; VRAM source ($1B00)
    ld de, NGN_SPRITE_00                ; RAM shadow destination
    ld bc, NGN_SPRITE_MAX_COUNT * 4     ; 128 bytes (32 sprites x 4 bytes)
    jp LDIRMV                           ; BIOS $0059: VRAM -> RAM & return



; ------------------------------------------------------------------------------
; NGN_SPRITE_UPDATE
; ------------------------------------------------------------------------------
; Purpose:
;   Uploads all 32 sprite attribute entries (128 bytes) from the RAM shadow
;   buffer (NGN_SPRITE_00..31) to VRAM NGN_SPRATR ($1B00).
;   Typically called once per frame during VBLANK.
;
; Input:
;   None
;
; Output:
;   Updates VRAM NGN_SPRATR ($1B00-$1B7F).
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

NGN_SPRITE_UPDATE:

    di
    ld de, NGN_SPRATR                   ; VRAM destination ($1B00)
    ld a, e
    out [NGN_PORT_VDP_CTRL], a          ; Set VRAM address LSB
    ld a, d
    and $3F
    or $40                              ; Select VRAM write command
    out [NGN_PORT_VDP_CTRL], a          ; Set VRAM address MSB

    ld hl, NGN_SPRITE_00                ; RAM shadow source (also gives VDP settle time)
    ld c, NGN_PORT_VDP_DATA             ; VDP data port ($98)
    ld b, NGN_SPRITE_MAX_COUNT * 4      ; 128 bytes (32 sprites x 4 bytes)

    ; ~36 real T-states/byte (incl. MSX1 M1 waits) -> safe even outside VBLANK
    @@WRITE_LOOP:
        outi                            ; Write [HL] to ($98), HL++, B--
        nop                             ; TMS9918A VRAM write recovery margin
        jr nz, @@WRITE_LOOP
    ei
    ret



; ------------------------------------------------------------------------------
; NGN_SPRITE_LOAD_DATA_ZX0
; ------------------------------------------------------------------------------
; Purpose:
;   Decompresses ZX0-packed sprite pattern data into NGN_RAM_BUFFER and uploads
;   it to VRAM NGN_SPRTBL ($3800) starting at pattern slot B.
;
; Input:
;   HL = Source address of ZX0-compressed sprite pattern data
;   B  = Starting pattern slot index (0-255 in 8x8 mode, 0-63 in 16x16 mode)
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Uncompressed data MUST NOT exceed NGN_RAM_BUFFER_SIZE (2048 bytes).
;   - Overwrites NGN_RAM_BUFFER.
;   - Guards against empty streams (BC=0) so BIOS LDIRVM never copies 64KB.
; ------------------------------------------------------------------------------

NGN_SPRITE_LOAD_DATA_ZX0:

    push hl                             ; Save ZX0 source address
    call NGN_SPRITE_CALC_VRAM_SLOT      ; DE = target VRAM address in NGN_SPRTBL
    pop hl                              ; HL = ZX0 source address
    push de                             ; Preserve VRAM destination

    ld de, NGN_RAM_BUFFER
    call NGN_ZX0_DECOMPRESS             ; DE = end of uncompressed data

    ex de, hl                           ; HL = RAM end
    ld de, NGN_RAM_BUFFER
    or a
    sbc hl, de                          ; HL = uncompressed byte count
    ld b, h
    ld c, l                             ; BC = byte count

    pop de                              ; DE = VRAM destination ($3800-$3FFF)
    ld a, b
    or c
    ret z                               ; Guard against empty stream (BC = 0)

    ; Clamp upload length so DE + BC never exceeds $4000 (avoids 16KB VRAM wrap)
    ld hl, $4000
    or a
    sbc hl, de                          ; HL = remaining bytes before $4000
    ret c                               ; DE > $4000 (defensive exit)
    ld a, h
    or l
    ret z                               ; DE == $4000 (no space left)

    push hl                             ; Save remaining space ($4000 - DE)
    sbc hl, bc                          ; Compare remaining space vs BC (CF=0 from OR L)
    pop hl
    jr nc, @@LEN_OK                     ; Remaining >= BC: keep BC as-is
    ld b, h                             ; Clamp BC to ($4000 - DE)
    ld c, l

    @@LEN_OK:
    ld hl, NGN_RAM_BUFFER
    jp LDIRVM                           ; BIOS $005C: RAM -> VRAM & return



; ------------------------------------------------------------------------------
; NGN_SPRITE_CALC_VRAM_SLOT (Internal / Utility Helper)
; ------------------------------------------------------------------------------
; Purpose:
;   Computes the O(1) VRAM destination address inside NGN_SPRTBL ($3800) for
;   pattern slot index B according to the active sprite size (8x8 vs 16x16).
;
; Input:
;   B = Pattern slot index (0-255 in 8x8 mode, 0-63 in 16x16 mode)
;
; Output:
;   DE = VRAM address ($3800-$3FFF)
;
; Modifies:
;   AF, DE, HL
; ------------------------------------------------------------------------------

NGN_SPRITE_CALC_VRAM_SLOT:

    ld a, [NGN_VDPR1]
    and $02                             ; Test SI bit (0 = 8x8, 2 = 16x16)
    ld a, b                             ; Preserves Z flag
    jr nz, @@MODE_16

    ; 8x8 mode: VRAM = $3800 + (slot * 8)
    ld l, a
    ld h, 0
    add hl, hl                          ; * 2
    add hl, hl                          ; * 4
    add hl, hl                          ; * 8
    jr @@ADD_BASE

    @@MODE_16:
    ; 16x16 mode: clamp slot to 0-63, VRAM = $3800 + (slot * 32)
    and $3F
    ld l, a
    ld h, 0
    add hl, hl                          ; * 2
    add hl, hl                          ; * 4
    add hl, hl                          ; * 8
    add hl, hl                          ; * 16
    add hl, hl                          ; * 32

    @@ADD_BASE:
    ld de, NGN_SPRTBL
    add hl, de
    ex de, hl                           ; Return result in DE
    ret



; ------------------------------------------------------------------------------
; NGN_SPRITE_GET_PTR
; ------------------------------------------------------------------------------
; Purpose:
;   Converts a sprite slot index (0-31) into its 4-byte RAM shadow address
;   (NGN_SPRITE_00..NGN_SPRITE_31), suitable for NGN_SPRITE_POSITION,
;   NGN_SPRITE_COLOR, or NGN_SPRITE_HIDE.
;
; Input:
;   A = Sprite slot index (0-31; masked to $1F)
;
; Output:
;   HL = RAM shadow address of the requested sprite slot
;
; Modifies:
;   AF, DE, HL (preserves BC)
; ------------------------------------------------------------------------------

NGN_SPRITE_GET_PTR:

    and $1F                             ; Clamp slot index to 0-31
    add a, a                            ; * 2
    add a, a                            ; * 4 bytes per sprite attribute entry
    ld e, a
    ld d, 0
    ld hl, NGN_SPRITE_00
    add hl, de
    ret



; ------------------------------------------------------------------------------
; NGN_SPRITE_CREATE
; ------------------------------------------------------------------------------
; Purpose:
;   Populates a sprite slot in the RAM shadow buffer with position, pattern,
;   and color/Early-Clock attributes. Automatically scales the pattern slot x4
;   when 16x16 sprite mode is active in NGN_VDPR1.
;
; Input:
;   A = Sprite slot index (0-31)
;   B = Pattern slot index (0-255 in 8x8 mode, 0-63 in 16x16 mode)
;   C = Color code (0-15; Bit 7 = Early Clock flag for negative X offset)
;   D = X coordinate (0-255)
;   E = Y coordinate (0-255; note MSX displays at Y+1, $D0 hides sprites)
;
; Output:
;   Updates the 4-byte RAM entry for sprite slot A.
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Call NGN_SPRITE_UPDATE during VBLANK to commit changes to VRAM.
; ------------------------------------------------------------------------------

NGN_SPRITE_CREATE:

    push de                             ; Preserve X (D) and Y (E)
    push af                             ; Preserve sprite slot index (A)

    ld a, [NGN_VDPR1]
    and $02                             ; Test 16x16 mode bit
    jr z, @@SET_ATTRIB
    ld a, b
    and $3F                             ; Clamp 16x16 pattern slot to 0-63
    add a, a
    add a, a                            ; Scale x4 for hardware SPRATR index
    ld b, a

    @@SET_ATTRIB:
    pop af                              ; Restore sprite slot index
    call NGN_SPRITE_GET_PTR             ; HL = NGN_SPRITE_XX (preserves BC)
    pop de                              ; Restore X (D) and Y (E)

    ld [hl], e                          ; +0: Y coordinate
    inc hl
    ld [hl], d                          ; +1: X coordinate
    inc hl
    ld [hl], b                          ; +2: Hardware pattern index
    inc hl
    ld [hl], c                          ; +3: Color & Early Clock bit
    ret



; ------------------------------------------------------------------------------
; NGN_SPRITE_POSITION
; ------------------------------------------------------------------------------
; Purpose:
;   Updates the X and Y coordinates of a sprite in the RAM shadow buffer.
;
; Input:
;   HL = RAM shadow address of sprite (NGN_SPRITE_XX, or from NGN_SPRITE_GET_PTR)
;   B  = X coordinate (0-255)
;   C  = Y coordinate (0-255)
;
; Output:
;   Updates [+0: Y] and [+1: X] in RAM.
;
; Modifies:
;   HL
; ------------------------------------------------------------------------------

NGN_SPRITE_POSITION:

    ld [hl], c                          ; +0: Y coordinate
    inc hl
    ld [hl], b                          ; +1: X coordinate
    ret



; ------------------------------------------------------------------------------
; NGN_SPRITE_COLOR
; ------------------------------------------------------------------------------
; Purpose:
;   Updates the color (and optional Early Clock bit) of a sprite in RAM.
;
; Input:
;   HL = RAM shadow address of sprite (NGN_SPRITE_XX, or from NGN_SPRITE_GET_PTR)
;   B  = Color byte (Bits 0-3 = palette color 0-15, Bit 7 = Early Clock)
;
; Output:
;   Updates [+3: Color/EC] in RAM.
;
; Modifies:
;   HL
; ------------------------------------------------------------------------------

NGN_SPRITE_COLOR:

    inc hl
    inc hl
    inc hl                              ; Advance to +3 (Color byte)
    ld [hl], b
    ret



; ------------------------------------------------------------------------------
; NGN_SPRITE_HIDE
; ------------------------------------------------------------------------------
; Purpose:
;   Moves a single sprite off-screen (Y = $E0 / 224, below the 192-line
;   active display) without terminating VDP rendering for subsequent slots.
;
; Input:
;   HL = RAM shadow address of sprite (NGN_SPRITE_XX, or from NGN_SPRITE_GET_PTR)
;
; Output:
;   Updates [+0: Y] to $E0 (off-screen below visible area).
;
; Modifies:
;   None
;
; Notes:
;   - Uses Y=$E0 instead of $D0 (208) because $D0 terminates VDP sprite
;     processing for all subsequent sprite slots on MSX1.
; ------------------------------------------------------------------------------

NGN_SPRITE_HIDE:

    ld [hl], NGN_SPRITE_OFFSCREEN_Y     ; Off-screen Y (avoids $D0 terminator side effect)
    ret



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_SPRITE_EOF:
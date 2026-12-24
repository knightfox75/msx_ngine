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
;   Module: SCREEN 2 Background Loader (ZX0)
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; NGN_BACKGROUND_CREATE_ZX0
; ------------------------------------------------------------------------------
; Purpose:
;   Disables video output, sequentially decompresses a full SCREEN 2 background
;   (9 contiguous ZX0 streams) into NGN_RAM_BUFFER, uploads them to their
;   respective VRAM banks, and re-enables the display.
;
;   Expected stream order in memory at [HL]:
;     1-3. Pattern Generator Banks 0, 1, 2 -> NGN_CHRTBL + 0 / +2048 / +4096
;     4-6. Color Table Banks 0, 1, 2       -> NGN_CLRTBL + 0 / +2048 / +4096
;     7-9. Name Table Banks 0, 1, 2        -> NGN_NAMTBL + 0 / +256  / +512
;
; Input:
;   HL = Source address of the 9 packed ZX0 streams in ROM/RAM
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Each uncompressed bank MUST NOT exceed NGN_RAM_BUFFER_SIZE (2048 bytes).
;     Standard forward ZX0 carries no length limit, so oversized streams can
;     still overflow NGN_RAM_BUFFER during decompression; the post-decompression
;     guard in @@DATA_TO_VRAM only prevents uploading out-of-bounds RAM to VRAM.
;   - Uses direct OTIR transfers under DISSCR blanking (safe on TMS9918A/V9938
;     in Z80 3.58 MHz mode).
;   - Overwrites the contents of NGN_RAM_BUFFER.
;   - Re-enables display (ENASCR) and interrupts (EI) upon return.
; ------------------------------------------------------------------------------

NGN_BACKGROUND_CREATE_ZX0:

    push hl                             ; Preserve source data pointer across BIOS call
    call DISSCR                         ; BIOS $0041: blank display during VRAM upload
    pop hl

    ; Upload Pattern Generator banks 0, 1, 2 (up to 2048 bytes each)
    ld de, NGN_CHRTBL
    call @@DATA_TO_VRAM
    ld de, NGN_CHRTBL + 2048
    call @@DATA_TO_VRAM
    ld de, NGN_CHRTBL + 4096
    call @@DATA_TO_VRAM

    ; Upload Color Table banks 0, 1, 2 (up to 2048 bytes each)
    ld de, NGN_CLRTBL
    call @@DATA_TO_VRAM
    ld de, NGN_CLRTBL + 2048
    call @@DATA_TO_VRAM
    ld de, NGN_CLRTBL + 4096
    call @@DATA_TO_VRAM

    ; Upload Name Table banks 0, 1, 2 (256 bytes each)
    ld de, NGN_NAMTBL
    call @@DATA_TO_VRAM
    ld de, NGN_NAMTBL + 256
    call @@DATA_TO_VRAM
    ld de, NGN_NAMTBL + 512
    call @@DATA_TO_VRAM

    jp ENASCR                           ; BIOS $0044: enable display & return



; ------------------------------------------------------------------------------
; @@DATA_TO_VRAM (Internal Helper)
; ------------------------------------------------------------------------------
; Purpose:
;   Decompresses one ZX0 block at HL into NGN_RAM_BUFFER and uploads it to
;   VRAM address DE using direct chunked OTIR writes under DISSCR blanking.
;   Skips upload if byte count is 0 or exceeds NGN_RAM_BUFFER_SIZE (2048).
;
; Input:
;   HL = Current ZX0 stream pointer
;   DE = Target VRAM base address
;
; Output:
;   HL = Pointer to next ZX0 stream immediately following the current block
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

@@DATA_TO_VRAM:

    push de                             ; Save VRAM destination address
    ld de, NGN_RAM_BUFFER               ; Decompress into 2KB RAM scratchpad
    call NGN_ZX0_DECOMPRESS             ; HL = next ZX0 stream, DE = RAM end

    ex de, hl                           ; HL = RAM end, DE = next ZX0 stream
    pop bc                              ; BC = VRAM destination address
    push de                             ; Preserve next ZX0 stream pointer

    ld de, NGN_RAM_BUFFER
    or a
    sbc hl, de                          ; HL = uncompressed byte count
    ld a, h
    or l
    jr z, @@SKIP_UPLOAD                 ; Guard against empty stream (count = 0)

    ; Post-decompression guard: skip upload if count > NGN_RAM_BUFFER_SIZE (2048)
    ld d, h
    ld e, l                             ; DE = byte count
    ld hl, NGN_RAM_BUFFER_SIZE          ; HL = max buffer size (2048)
    or a                                ; Clear CF
    sbc hl, de                          ; CF = 1 if count > 2048
    jr c, @@SKIP_UPLOAD

    ; BC = VRAM destination, DE = byte count (1..2048)
    di
    ld a, c
    out [NGN_PORT_VDP_CTRL], a          ; Set VRAM address LSB
    ld a, b
    and $3F
    or $40                              ; Select VRAM write command
    out [NGN_PORT_VDP_CTRL], a          ; Set VRAM address MSB

    ld hl, NGN_RAM_BUFFER               ; RAM source (also gives VDP settle time)
    ld c, NGN_PORT_VDP_DATA             ; VDP data port ($98)

    ; Upload full 256-byte chunks via OTIR (safe under DISSCR blanking)
    ld a, d                             ; A = number of full 256-byte blocks
    or a
    jr z, @@UPLOAD_TAIL
    ld b, 0                             ; B = 0 means 256 bytes for OTIR
    @@UPLOAD_PAGES:
        otir
        dec a
        jr nz, @@UPLOAD_PAGES

    ; Upload remaining 1..255 bytes
    @@UPLOAD_TAIL:
    ld a, e
    or a
    jr z, @@UPLOAD_DONE
    ld b, a
    otir

    @@UPLOAD_DONE:
    ei

    @@SKIP_UPLOAD:
    pop hl                              ; HL = next ZX0 stream pointer
    ret



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_BACKGROUND_EOF:
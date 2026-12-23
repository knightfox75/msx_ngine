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
;   VRAM address DE via BIOS LDIRVM. Guards against BC=0 (which BIOS LDIRVM
;   would interpret as 65536 bytes).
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
    push bc                             ; Preserve VRAM destination address

    ld de, NGN_RAM_BUFFER
    or a
    sbc hl, de                          ; HL = uncompressed byte count
    ld b, h
    ld c, l                             ; BC = byte count for LDIRVM

    pop de                              ; DE = VRAM destination address
    ld a, b
    or c
    jr z, @@SKIP_UPLOAD                 ; Guard against empty stream (BC = 0)

    ld hl, NGN_RAM_BUFFER               ; HL = RAM source address
    call LDIRVM                         ; BIOS $005C: transfer RAM -> VRAM

    @@SKIP_UPLOAD:
    pop hl                              ; HL = next ZX0 stream pointer
    ret



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_BACKGROUND_EOF:
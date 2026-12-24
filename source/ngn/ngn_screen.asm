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
;   Module: VDP Screen Modes & Function Keys Control
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; NGN_SCREEN_SET_MODE_0
; ------------------------------------------------------------------------------
; Purpose:
;   Initializes VDP in SCREEN 0 (40x24 text mode on MSX1, up to 80x24 on MSX2+),
;   clears the screen, and applies foreground/background colors.
;   (Hardware sprites are not supported by the VDP in SCREEN 0.)
;
; Input:
;   B = Foreground text color (0-15)
;   C = Background color (0-15)
;   D = Border color (unused by VDP in SCREEN 0; stored in BDRCLR)
;   E = Screen width in columns (1-40 on MSX1, 1-80 on MSX2+)
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Updates LINL40 before calling BIOS INITXT so the screen clears cleanly
;     at the target width.
; ------------------------------------------------------------------------------

NGN_SCREEN_SET_MODE_0:

    ld a, e
    ld [NGN_SYS_LINL40], a              ; Set SCREEN 0 width before INITXT
    call @@SET_COLORS                   ; Write FORCLR, BAKCLR, BDRCLR
    call INITXT                         ; BIOS $006C: initialize text mode & clear screen
    jp CHGCLR                           ; BIOS $0062: apply VDP color register & return



; ------------------------------------------------------------------------------
; NGN_SCREEN_SET_MODE_1
; ------------------------------------------------------------------------------
; Purpose:
;   Initializes VDP in SCREEN 1 (32x24 tile/text mode, sprites enabled at
;   8x8 unmagnified by default), clears the screen, and applies colors.
;
; Input:
;   B = Foreground color (0-15)
;   C = Background color (0-15)
;   D = Border color (0-15)
;   E = Screen width in columns (1-32)
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

NGN_SCREEN_SET_MODE_1:

    ld a, e
    ld [NGN_SYS_LINL32], a              ; Set SCREEN 1 width before INIT32
    call @@SET_COLORS                   ; Write FORCLR, BAKCLR, BDRCLR
    call INIT32                         ; BIOS $006F: initialize SCREEN 1 & clear screen
    jp CHGCLR                           ; BIOS $0062: apply VDP color register & return



; ------------------------------------------------------------------------------
; NGN_SCREEN_SET_MODE_2
; ------------------------------------------------------------------------------
; Purpose:
;   Initializes VDP in SCREEN 2 (256x192 Graphics 1 mode, sprites enabled at
;   8x8 unmagnified by default), clears VRAM tables, and applies default colors.
;
; Input:
;   B = Foreground color (0-15)
;   C = Background color (0-15)
;   D = Border color (0-15)
;   E = Unused
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
;
; Notes:
;   - Call NGN_SPRITE_MODE_* after this routine if 16x16 or magnified sprites
;     are required, since BIOS INIGRP resets VDP R1 to 8x8 unmagnified.
; ------------------------------------------------------------------------------

NGN_SCREEN_SET_MODE_2:

    call @@SET_COLORS                   ; Write FORCLR, BAKCLR, BDRCLR
    call INIGRP                         ; BIOS $0072: initialize SCREEN 2 & clear VRAM
    jp CHGCLR                           ; BIOS $0062: apply VDP color register & return



; ------------------------------------------------------------------------------
; NGN_SCREEN_SET_MODE_3
; ------------------------------------------------------------------------------
; Purpose:
;   Initializes VDP in SCREEN 3 (64x48 Multicolor mode, sprites enabled at
;   8x8 unmagnified by default), clears VRAM tables, and applies default colors.
;
; Input:
;   B = Foreground color (0-15)
;   C = Background color (0-15)
;   D = Border color (0-15)
;   E = Unused
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

NGN_SCREEN_SET_MODE_3:

    call @@SET_COLORS                   ; Write FORCLR, BAKCLR, BDRCLR
    call INIMLT                         ; BIOS $0075: initialize SCREEN 3 & clear VRAM
    jp CHGCLR                           ; BIOS $0062: apply VDP color register & return



; ------------------------------------------------------------------------------
; @@SET_COLORS (Internal Helper)
; ------------------------------------------------------------------------------
; Purpose:
;   Stores foreground, background, and border colors in BIOS system variables
;   FORCLR ($F3E9), BAKCLR ($F3EA), and BDRCLR ($F3EB).
;
; Input:
;   B = Foreground color, C = Background color, D = Border color
;
; Modifies:
;   HL
; ------------------------------------------------------------------------------

@@SET_COLORS:

    ld hl, NGN_COLOR_ADDR
    ld [hl], b                          ; FORCLR ($F3E9)
    inc hl
    ld [hl], c                          ; BAKCLR ($F3EA)
    inc hl
    ld [hl], d                          ; BDRCLR ($F3EB)
    ret



; ------------------------------------------------------------------------------
; NGN_SCREEN_KEYS_ON
; ------------------------------------------------------------------------------
; Purpose:
;   Displays the bottom-row BASIC function key labels on screen (SCREEN 0/1).
;
; Input:
;   None
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

NGN_SCREEN_KEYS_ON:

    jp DSPFNK                           ; BIOS $00CF: show function key bar



; ------------------------------------------------------------------------------
; NGN_SCREEN_KEYS_OFF
; ------------------------------------------------------------------------------
; Purpose:
;   Hides the bottom-row BASIC function key labels on screen (SCREEN 0/1).
;
; Input:
;   None
;
; Output:
;   None
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

NGN_SCREEN_KEYS_OFF:

    jp ERAFNK                           ; BIOS $00CC: hide function key bar



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_SCREEN_EOF:
;*******************************************************************************
;
;   N'gine for MSX (Z80 Assembly)
;   Version 1.0.0
;
;   (C) 2027 Cesar Rincon "NightFox"
;   https://nightfoxandco.com
;   contact@nightfoxandco.com
;
;   Licensed under the MIT License
;   Compile with asMSX 1.2 or higher (https://github.com/Fubukimaru/asMSX)
;
;   Module: Example 01 Data — 3D Starfield Sprites (ZX0), Vectors & Intro Texts
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; ZX0-Compressed 8x8 Star Sprite Patterns (4 slots = 32 bytes uncompressed)
; ------------------------------------------------------------------------------
; Slot 0: 1x1 pixel distant star
; Slot 1: 2x2 pixel mid-far star
; Slot 2: 3x3 pixel mid-near cross star
; Slot 3: 5x5 pixel close flare star
; ------------------------------------------------------------------------------

STAR_SPRITE_ZX0:
    db $88, $00, $92, $10, $00, $A8, $18, $00
    db $20, $9A, $10, $38, $10, $00, $10, $8A
    db $7C, $10, $B5, $00, $55, $58



; ------------------------------------------------------------------------------
; 32-Direction Radial Velocity Table (Signed 8-bit DX, DY; radius ~32)
; Shifted by +5.625 deg so no star travels strictly along horizontal/vertical axes.
; ------------------------------------------------------------------------------

STAR_DIR_TABLE:
    ; Quadrant I (+X, +Y)
    db  32,   3,   31,   9,   28,  15,   25,  20
    db  20,  25,   15,  28,    9,  31,    3,  32
    ; Quadrant II (-X, +Y)
    db  -3,  32,   -9,  31,  -15,  28,  -20,  25
    db -25,  20,  -28,  15,  -31,   9,  -32,   3
    ; Quadrant III (-X, -Y)
    db -32,  -3,  -31,  -9,  -28, -15,  -25, -20
    db -20, -25,  -15, -28,   -9, -31,   -3, -32
    ; Quadrant IV (+X, -Y)
    db   3, -32,    9, -31,   15, -28,   20, -25
    db  25, -20,   28, -15,   31,  -9,   32,  -3



; ------------------------------------------------------------------------------
; Cycling Intro Text Strings (20 chars per line, null-terminated)
; Fixed 20-char width cleanly overwrites previous lines with zero flicker.
; ------------------------------------------------------------------------------

STAR_TEXT_PTRS:
    dw STAR_MSG_0_L1, STAR_MSG_0_L2
    dw STAR_MSG_1_L1, STAR_MSG_1_L2
    dw STAR_MSG_2_L1, STAR_MSG_2_L2
    dw STAR_MSG_3_L1, STAR_MSG_3_L2

STAR_MSG_0_L1:  db "   N'GINE FOR MSX   ", $00
STAR_MSG_0_L2:  db "  Z80 ASM RUNTIME   ", $00

STAR_MSG_1_L1:  db "    3D STARFIELD    ", $00
STAR_MSG_1_L2:  db " 32 HW SPRITES 8X8  ", $00

STAR_MSG_2_L1:  db "    POWERED BY      ", $00
STAR_MSG_2_L2:  db "   ASMSX AND ZX0    ", $00

STAR_MSG_3_L1:  db "   PRESS ANY KEY    ", $00
STAR_MSG_3_L2:  db "     TO REBOOT      ", $00



;*******************************************************************************
; End of File
;*******************************************************************************
EX01_DATA_EOF:
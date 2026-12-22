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
;   Example 02: SCREEN 2 Background (ZX0) + Interactive 16x16 Sprite
;   Build from repo root: asmsx ex02_screen2_bg.asm ex02_screen2_bg.rom
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; Compiler Directives & Output Format Selection
; ------------------------------------------------------------------------------

.BIOS

OUTPUT_FORMAT_BINARY    = 1
OUTPUT_FORMAT_ROM       = 2
OUTPUT_FORMAT_CAS       = 4

;.INCLUDE "formats/f_binary.asm"
.INCLUDE "formats/f_rom.asm"
;.INCLUDE "formats/f_cas.asm"



; ------------------------------------------------------------------------------
; N'gine Constants & Page 1 ROM Bootstrap
; ------------------------------------------------------------------------------

.INCLUDE "ngn/ngn_consts.asm"
.INCLUDE "ngn/ngn_boot.asm"



; ------------------------------------------------------------------------------
; Example 02 User Variables in Free Page 3 RAM (after NGN_VARS_EOF: $C8F5+)
; ------------------------------------------------------------------------------

SHIP_SPEED              .EQU    2
SHIP_MIN_X              .EQU    8       ; Keep inside 8px border frame
SHIP_MAX_X              .EQU    232     ; 256 - 8 - 16
SHIP_MIN_Y              .EQU    8
SHIP_MAX_Y              .EQU    167     ; 192 - 8 - 16 - 1 (MSX Y+1 hardware offset)

SHIP_X                  .EQU    NGN_VARS_EOF
SHIP_Y                  .EQU    NGN_VARS_EOF + 1
SHIP_COLOR              .EQU    NGN_VARS_EOF + 2



; ------------------------------------------------------------------------------
; FUNCTION_MAIN — Application Entry Point
; ------------------------------------------------------------------------------
; Purpose:
;   Initializes N'gine in SCREEN 2 with 16x16 sprites, loads a 9-stream ZX0
;   background (BG_DEMO_IMAGE), uploads a 16x16 ship sprite (DEMO_SHIP_SPRITE),
;   and runs a 50/60Hz VSYNC loop controlled by Cursor keys or Joystick 1.
;   Press SPACE / Trigger 1 to cycle sprite color, or ESC to reboot.
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

FUNCTION_MAIN:

    call NGN_START

    ; Configure SCREEN 2: White FG ($0F), Black BG ($01), Black Border ($01)
    ld bc, $0F01
    ld de, $0100
    call NGN_SCREEN_SET_MODE_2

    ; Must follow NGN_SCREEN_SET_MODE_2 (BIOS INIGRP resets R1 to 8x8)
    call NGN_SPRITE_MODE_16x16
    call NGN_SPRITE_RESET

    ; Load 9-stream ZX0 SCREEN 2 background (handles DISSCR / ENASCR internally)
    ld hl, BG_DEMO_IMAGE
    call NGN_BACKGROUND_CREATE_ZX0

    ; Load ZX0 16x16 sprite pattern into slot 0 of VRAM SPRTBL ($3800)
    ld hl, DEMO_SHIP_SPRITE
    ld b, 0
    call NGN_SPRITE_LOAD_DATA_ZX0

    ; Initialize player ship state and create two layered 16x16 sprites
    ld a, 120
    ld [SHIP_X], a
    ld a, 88
    ld [SHIP_Y], a
    ld a, 8                             ; Medium Red (body layer color)
    ld [SHIP_COLOR], a

    ; Sprite 0 — Detail layer (top priority, Light Yellow #11)
    ld a, 0                             ; Sprite slot 0
    ld b, 0                             ; Pattern slot 0 (Frame 0)
    ld c, 11                            ; Color: Light Yellow
    ld de, $7858                        ; D = X (120), E = Y (88)
    call NGN_SPRITE_CREATE

    ; Sprite 1 — Body layer (underneath, Medium Red #8)
    ld a, 1                             ; Sprite slot 1
    ld b, 1                             ; Pattern slot 1 (Frame 1)
    ld c, 8                             ; Color: Medium Red
    ld de, $7858                        ; D = X (120), E = Y (88)
    call NGN_SPRITE_CREATE

    call NGN_SPRITE_UPDATE


    ; Main VSYNC-synchronized loop
    @@MAIN_LOOP:
        call NGN_SYSTEM_WAIT_VSYNC
        call NGN_SPRITE_UPDATE          ; Upload sprite attributes during VBLANK

        call NGN_KEYBOARD_READ
        call NGN_PSG_READ_JOY1

        ; Exit cleanly on ESC key press
        ld a, [NGN_KEY_ESC]
        and NGN_KEY_STATE_PRESS
        jp nz, FUNCTION_EXIT

        ; --- Horizontal movement (Cursor Left/Right or Joystick 1) ---
        ld a, [NGN_KEY_LEFT]
        ld b, a
        ld a, [NGN_JOY1_LEFT]
        or b
        and NGN_KEY_STATE_HELD
        jr z, @@CHECK_RIGHT

        ld a, [SHIP_X]
        cp SHIP_MIN_X + SHIP_SPEED
        jr c, @@CLAMP_LEFT
        sub SHIP_SPEED
        jr @@STORE_LEFT
        @@CLAMP_LEFT:
        ld a, SHIP_MIN_X
        @@STORE_LEFT:
        ld [SHIP_X], a

        @@CHECK_RIGHT:
        ld a, [NGN_KEY_RIGHT]
        ld b, a
        ld a, [NGN_JOY1_RIGHT]
        or b
        and NGN_KEY_STATE_HELD
        jr z, @@CHECK_UP

        ld a, [SHIP_X]
        cp SHIP_MAX_X - SHIP_SPEED + 1
        jr nc, @@CLAMP_RIGHT
        add a, SHIP_SPEED
        jr @@STORE_RIGHT
        @@CLAMP_RIGHT:
        ld a, SHIP_MAX_X
        @@STORE_RIGHT:
        ld [SHIP_X], a

        ; --- Vertical movement (Cursor Up/Down or Joystick 1) ---
        @@CHECK_UP:
        ld a, [NGN_KEY_UP]
        ld b, a
        ld a, [NGN_JOY1_UP]
        or b
        and NGN_KEY_STATE_HELD
        jr z, @@CHECK_DOWN

        ld a, [SHIP_Y]
        cp SHIP_MIN_Y + SHIP_SPEED
        jr c, @@CLAMP_UP
        sub SHIP_SPEED
        jr @@STORE_UP
        @@CLAMP_UP:
        ld a, SHIP_MIN_Y
        @@STORE_UP:
        ld [SHIP_Y], a

        @@CHECK_DOWN:
        ld a, [NGN_KEY_DOWN]
        ld b, a
        ld a, [NGN_JOY1_DOWN]
        or b
        and NGN_KEY_STATE_HELD
        jr z, @@CHECK_COLOR

        ld a, [SHIP_Y]
        cp SHIP_MAX_Y - SHIP_SPEED + 1
        jr nc, @@CLAMP_DOWN
        add a, SHIP_SPEED
        jr @@STORE_DOWN
        @@CLAMP_DOWN:
        ld a, SHIP_MAX_Y
        @@STORE_DOWN:
        ld [SHIP_Y], a

        ; --- Cycle sprite color (2..15) on SPACE or Trigger 1 edge ---
        @@CHECK_COLOR:
        ld a, [NGN_KEY_SPACE]
        ld b, a
        ld a, [NGN_JOY1_TG1]
        or b
        and NGN_KEY_STATE_PRESS
        jr z, @@APPLY_SPRITE

        ld a, [SHIP_COLOR]
        inc a
        cp 16
        jr c, @@STORE_COLOR
        ld a, 2                         ; Skip 0 (transparent) and 1 (black)
        @@STORE_COLOR:
        ld [SHIP_COLOR], a

        ; --- Update both layered ship sprites in RAM shadow buffer ---
        @@APPLY_SPRITE:
        ld a, [SHIP_X]
        ld b, a
        ld a, [SHIP_Y]
        ld c, a

        ; Sprite 0 — Detail layer (keeps Light Yellow #11)
        ld hl, NGN_SPRITE_00
        call NGN_SPRITE_POSITION        ; Modifies only HL (preserves BC)

        ; Sprite 1 — Body layer (position + cycleable SHIP_COLOR)
        ld hl, NGN_SPRITE_01
        call NGN_SPRITE_POSITION

        ld hl, NGN_SPRITE_01
        ld a, [SHIP_COLOR]
        ld b, a
        call NGN_SPRITE_COLOR

        jp @@MAIN_LOOP



; ------------------------------------------------------------------------------
; FUNCTION_EXIT
; ------------------------------------------------------------------------------
; Purpose:
;   Restores original H.TIMI hook and performs a clean MSX reset.
; ------------------------------------------------------------------------------

FUNCTION_EXIT:

    call NGN_SYSTEM_VSYNC_HOOK_OFF
    jp CHKRAM



; ------------------------------------------------------------------------------
; N'gine Runtime Library & Example Data
; ------------------------------------------------------------------------------

.INCLUDE "ngn/ngn.asm"
.INCLUDE "data/ex02_screen2_bg_data.asm"



;*******************************************************************************
; End of File
;*******************************************************************************
EX02_SCREEN2_BG_EOF:
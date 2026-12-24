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
;   Module: System Variables & RAM Pool Allocation
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; System Variables Layout
; Total RAM footprint: 2293 bytes ($08F5 bytes)
; Note: Literal sizes are used here because format files include ngn_vars.asm
;       before ngn_consts.asm is parsed.
; ------------------------------------------------------------------------------



; ------------------------------------------------------------------------------
; Keyboard Matrix State Array (89 bytes)
; Bit layout per byte: [Bit 3: LAST] [Bit 2: UP] [Bit 1: PRESS] [Bit 0: HELD]
; ------------------------------------------------------------------------------

; Row 0
NGN_KEY_0:              ds  1   ; Key 0
NGN_KEY_1:              ds  1   ; Key 1
NGN_KEY_2:              ds  1   ; Key 2
NGN_KEY_3:              ds  1   ; Key 3
NGN_KEY_4:              ds  1   ; Key 4
NGN_KEY_5:              ds  1   ; Key 5
NGN_KEY_6:              ds  1   ; Key 6
NGN_KEY_7:              ds  1   ; Key 7

; Row 1
NGN_KEY_8:              ds  1   ; Key 8
NGN_KEY_9:              ds  1   ; Key 9
NGN_KEY_MINUS:          ds  1   ; Key -
NGN_KEY_EQUAL:          ds  1   ; Key =
NGN_KEY_BACKSLASH:      ds  1   ; Key \
NGN_KEY_LEFT_BRACKET:   ds  1   ; Key [
NGN_KEY_RIGHT_BRACKET:  ds  1   ; Key ]
NGN_KEY_SEMICOLON:      ds  1   ; Key ;

; Row 2
NGN_KEY_APOSTROPHE:     ds  1   ; Key '
NGN_KEY_GRAVE:          ds  1   ; Key `
NGN_KEY_COMMA:          ds  1   ; Key ,
NGN_KEY_PERIOD:         ds  1   ; Key .
NGN_KEY_SLASH:          ds  1   ; Key /
NGN_KEY_DEAD:           ds  1   ; Key DEAD KEY
NGN_KEY_A:              ds  1   ; Key A
NGN_KEY_B:              ds  1   ; Key B

; Row 3
NGN_KEY_C:              ds  1   ; Key C
NGN_KEY_D:              ds  1   ; Key D
NGN_KEY_E:              ds  1   ; Key E
NGN_KEY_F:              ds  1   ; Key F
NGN_KEY_G:              ds  1   ; Key G
NGN_KEY_H:              ds  1   ; Key H
NGN_KEY_I:              ds  1   ; Key I
NGN_KEY_J:              ds  1   ; Key J

; Row 4
NGN_KEY_K:              ds  1   ; Key K
NGN_KEY_L:              ds  1   ; Key L
NGN_KEY_M:              ds  1   ; Key M
NGN_KEY_N:              ds  1   ; Key N
NGN_KEY_O:              ds  1   ; Key O
NGN_KEY_P:              ds  1   ; Key P
NGN_KEY_Q:              ds  1   ; Key Q
NGN_KEY_R:              ds  1   ; Key R

; Row 5
NGN_KEY_S:              ds  1   ; Key S
NGN_KEY_T:              ds  1   ; Key T
NGN_KEY_U:              ds  1   ; Key U
NGN_KEY_V:              ds  1   ; Key V
NGN_KEY_W:              ds  1   ; Key W
NGN_KEY_X:              ds  1   ; Key X
NGN_KEY_Y:              ds  1   ; Key Y
NGN_KEY_Z:              ds  1   ; Key Z

; Row 6
NGN_KEY_SHIFT:          ds  1   ; Key SHIFT
NGN_KEY_CTRL:           ds  1   ; Key CTRL
NGN_KEY_GRAPH:          ds  1   ; Key GRAPH
NGN_KEY_CAPS:           ds  1   ; Key CAPS
NGN_KEY_CODE:           ds  1   ; Key CODE
NGN_KEY_F1:             ds  1   ; Key F1
NGN_KEY_F2:             ds  1   ; Key F2
NGN_KEY_F3:             ds  1   ; Key F3

; Row 7
NGN_KEY_F4:             ds  1   ; Key F4
NGN_KEY_F5:             ds  1   ; Key F5
NGN_KEY_ESC:            ds  1   ; Key ESC
NGN_KEY_TAB:            ds  1   ; Key TAB
NGN_KEY_STOP:           ds  1   ; Key STOP
NGN_KEY_BS:             ds  1   ; Key BS
NGN_KEY_SELECT:         ds  1   ; Key SELECT
NGN_KEY_RETURN:         ds  1   ; Key RETURN

; Row 8
NGN_KEY_SPACE:          ds  1   ; Key SPACE
NGN_KEY_HOME:           ds  1   ; Key HOME
NGN_KEY_INS:            ds  1   ; Key INS
NGN_KEY_DEL:            ds  1   ; Key DEL
NGN_KEY_LEFT:           ds  1   ; Key CURSOR LEFT
NGN_KEY_UP:             ds  1   ; Key CURSOR UP
NGN_KEY_DOWN:           ds  1   ; Key CURSOR DOWN
NGN_KEY_RIGHT:          ds  1   ; Key CURSOR RIGHT

; Row 9
NGN_KEY_NUM_ASTERISK:   ds  1   ; Key NUM *
NGN_KEY_NUM_PLUS:       ds  1   ; Key NUM +
NGN_KEY_NUM_SLASH:      ds  1   ; Key NUM /
NGN_KEY_NUM_0:          ds  1   ; Key NUM 0
NGN_KEY_NUM_1:          ds  1   ; Key NUM 1
NGN_KEY_NUM_2:          ds  1   ; Key NUM 2
NGN_KEY_NUM_3:          ds  1   ; Key NUM 3
NGN_KEY_NUM_4:          ds  1   ; Key NUM 4

; Row 10
NGN_KEY_NUM_5:          ds  1   ; Key NUM 5
NGN_KEY_NUM_6:          ds  1   ; Key NUM 6
NGN_KEY_NUM_7:          ds  1   ; Key NUM 7
NGN_KEY_NUM_8:          ds  1   ; Key NUM 8
NGN_KEY_NUM_9:          ds  1   ; Key NUM 9
NGN_KEY_NUM_MINUS:      ds  1   ; Key NUM -
NGN_KEY_NUM_COMMA:      ds  1   ; Key NUM ,
NGN_KEY_NUM_PERIOD:     ds  1   ; Key NUM .

; Aggregate key state
NGN_KEY_ANY:            ds  1   ; Logical OR of all 88 matrix keys



; ------------------------------------------------------------------------------
; Joystick State Array (12 bytes)
; Bit layout per byte: [Bit 3: LAST] [Bit 2: UP] [Bit 1: PRESS] [Bit 0: HELD]
; ------------------------------------------------------------------------------

NGN_JOY1_UP:            ds  1   ; Joystick 1 Up
NGN_JOY1_DOWN:          ds  1   ; Joystick 1 Down
NGN_JOY1_LEFT:          ds  1   ; Joystick 1 Left
NGN_JOY1_RIGHT:         ds  1   ; Joystick 1 Right
NGN_JOY1_TG1:           ds  1   ; Joystick 1 Trigger 1 (Button A)
NGN_JOY1_TG2:           ds  1   ; Joystick 1 Trigger 2 (Button B)

NGN_JOY2_UP:            ds  1   ; Joystick 2 Up
NGN_JOY2_DOWN:          ds  1   ; Joystick 2 Down
NGN_JOY2_LEFT:          ds  1   ; Joystick 2 Left
NGN_JOY2_RIGHT:         ds  1   ; Joystick 2 Right
NGN_JOY2_TG1:           ds  1   ; Joystick 2 Trigger 1 (Button A)
NGN_JOY2_TG2:           ds  1   ; Joystick 2 Trigger 2 (Button B)



; ------------------------------------------------------------------------------
; Sprite Attribute Shadow Buffer (128 bytes: 32 sprites x 4 bytes)
; Byte layout per entry: [+0: Y] [+1: X] [+2: Pattern (0-255)] [+3: Color/EC]
; ------------------------------------------------------------------------------

NGN_SPRITE_00:          ds  4   ; Sprite slot 00 attributes
NGN_SPRITE_01:          ds  4   ; Sprite slot 01 attributes
NGN_SPRITE_02:          ds  4   ; Sprite slot 02 attributes
NGN_SPRITE_03:          ds  4   ; Sprite slot 03 attributes
NGN_SPRITE_04:          ds  4   ; Sprite slot 04 attributes
NGN_SPRITE_05:          ds  4   ; Sprite slot 05 attributes
NGN_SPRITE_06:          ds  4   ; Sprite slot 06 attributes
NGN_SPRITE_07:          ds  4   ; Sprite slot 07 attributes
NGN_SPRITE_08:          ds  4   ; Sprite slot 08 attributes
NGN_SPRITE_09:          ds  4   ; Sprite slot 09 attributes
NGN_SPRITE_10:          ds  4   ; Sprite slot 10 attributes
NGN_SPRITE_11:          ds  4   ; Sprite slot 11 attributes
NGN_SPRITE_12:          ds  4   ; Sprite slot 12 attributes
NGN_SPRITE_13:          ds  4   ; Sprite slot 13 attributes
NGN_SPRITE_14:          ds  4   ; Sprite slot 14 attributes
NGN_SPRITE_15:          ds  4   ; Sprite slot 15 attributes
NGN_SPRITE_16:          ds  4   ; Sprite slot 16 attributes
NGN_SPRITE_17:          ds  4   ; Sprite slot 17 attributes
NGN_SPRITE_18:          ds  4   ; Sprite slot 18 attributes
NGN_SPRITE_19:          ds  4   ; Sprite slot 19 attributes
NGN_SPRITE_20:          ds  4   ; Sprite slot 20 attributes
NGN_SPRITE_21:          ds  4   ; Sprite slot 21 attributes
NGN_SPRITE_22:          ds  4   ; Sprite slot 22 attributes
NGN_SPRITE_23:          ds  4   ; Sprite slot 23 attributes
NGN_SPRITE_24:          ds  4   ; Sprite slot 24 attributes
NGN_SPRITE_25:          ds  4   ; Sprite slot 25 attributes
NGN_SPRITE_26:          ds  4   ; Sprite slot 26 attributes
NGN_SPRITE_27:          ds  4   ; Sprite slot 27 attributes
NGN_SPRITE_28:          ds  4   ; Sprite slot 28 attributes
NGN_SPRITE_29:          ds  4   ; Sprite slot 29 attributes
NGN_SPRITE_30:          ds  4   ; Sprite slot 30 attributes
NGN_SPRITE_31:          ds  4   ; Sprite slot 31 attributes



; ------------------------------------------------------------------------------
; System & Generic Runtime Variables (16 bytes)
; ------------------------------------------------------------------------------

NGN_RANDOM_SEED:        ds  1   ; 8-bit PRNG state
NGN_VSYNC_FLAG:         ds  1   ; Set to 1 by H.TIMI hook on VDP VBLANK
NGN_H_TIMI_BACKUP:      ds  5   ; Saved original 5-byte H.TIMI ($FD9F) hook
NGN_H_TIMI_ACTIVE:      ds  1   ; Hook state flag (0 = inactive, 1 = installed)
NGN_TEMP_VAR:           ds  8   ; Internal scratchpad (BCD / text conversion)



; ------------------------------------------------------------------------------
; General-Purpose Memory Pool (2048 bytes)
; Shared by ZX0 background/sprite decompression routines.
; ------------------------------------------------------------------------------

NGN_RAM_BUFFER:         ds  2048



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_VARS_EOF:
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
;   Module: Master Library Include Aggregator
;
;   Note: ngn_vars.asm is included by formats/f_*.asm, and ngn_consts.asm +
;         ngn_boot.asm are included at the top of the main project file so that
;         ROM bootstrap code always resides in Page 1 ($4000-$7FFF).
;
;*******************************************************************************



; ZX0 Data Decompressor
.INCLUDE "ngn/ngn_zx0.asm"

; System Timing, VSYNC Hook & PRNG
.INCLUDE "ngn/ngn_system.asm"

; Packed BCD Math Routines
.INCLUDE "ngn/ngn_math.asm"

; VDP Screen Mode & Function Keys Control
.INCLUDE "ngn/ngn_screen.asm"

; PSG Sound & Joystick Routines
.INCLUDE "ngn/ngn_psg.asm"

; Keyboard Matrix Scanner
.INCLUDE "ngn/ngn_keyboard.asm"

; SCREEN 2 Background Loader (ZX0)
.INCLUDE "ngn/ngn_background.asm"

; Hardware Sprite Management
.INCLUDE "ngn/ngn_sprite.asm"

; Text Output, BCD/Integer Formatting & Cursor Control
.INCLUDE "ngn/ngn_text.asm"

; Library Initialization Entry Point
.INCLUDE "ngn/ngn_start.asm"



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_EOF:
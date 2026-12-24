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
;   Module: Program Text Strings (Null-Terminated ASCII)
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; Text Strings ($0D = CR, $0A = LF, $00 = Null Terminator)
; ------------------------------------------------------------------------------

TEXT_HELLO_WORLD:
    db  "Hello World!", $0D, $0A
    db  $00

TEXT_RESTART:
    db  "REBOOTING...", $0D, $0A
    db  $00



;*******************************************************************************
; End of File
;*******************************************************************************
TEXT_EOF:
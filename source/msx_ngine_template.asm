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
;   Module: Project Root & Build Configuration
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; Compiler Directives
; ------------------------------------------------------------------------------

.BIOS                                   ; Enable official MSX BIOS routine labels



; ------------------------------------------------------------------------------
; Output Format Selection (Uncomment exactly ONE target)
; ------------------------------------------------------------------------------

OUTPUT_FORMAT_BINARY    = 1             ; MSX-BASIC BLOADable binary (.BIN)
OUTPUT_FORMAT_ROM       = 2             ; 32KB ROM cartridge (.ROM)
; OUTPUT_FORMAT_COM     = 3             ; Reserved for MSX-DOS (.COM)
OUTPUT_FORMAT_CAS       = 4             ; BASIC cassette image + audio (.CAS / .WAV)

;.INCLUDE "formats/f_binary.asm"        ; .BIN (Page 2, $8000)
.INCLUDE "formats/f_rom.asm"            ; .ROM (32KB, Page 1-2, $4000-$BFFF)
;.INCLUDE "formats/f_cas.asm"           ; .CAS + .WAV (Page 2, $8000)



; ------------------------------------------------------------------------------
; Constants & Program Bootstrap (Must precede user code in Page 1 for ROMs)
; ------------------------------------------------------------------------------

.INCLUDE "ngn/ngn_consts.asm"           ; N'gine constants (.EQU only, 0 bytes)
.INCLUDE "ngn/ngn_boot.asm"             ; Entry point & ROM H.STKE slot/stack setup



; ------------------------------------------------------------------------------
; Application Code
; ------------------------------------------------------------------------------

.INCLUDE "prog/main.asm"                ; User application (FUNCTION_MAIN / EXIT)



; ------------------------------------------------------------------------------
; N'gine Runtime Library
; ------------------------------------------------------------------------------

.INCLUDE "ngn/ngn.asm"                  ; Core N'gine modules



; ------------------------------------------------------------------------------
; Program Data
; ------------------------------------------------------------------------------

.INCLUDE "data/text.asm"                ; Application text strings



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_TEMPLATE_EOF:
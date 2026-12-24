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
;   Module: 32KB ROM Cartridge Build Directives (.ROM)
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; Build Target Selection
; ------------------------------------------------------------------------------

OUTPUT_FORMAT = 2                       ; Select 32KB ROM cartridge output format



; ------------------------------------------------------------------------------
; System Variables & RAM Pool Placement (Page 3: $C000-$FFFF)
; ------------------------------------------------------------------------------
; Placing variables at the base of Page 3 ($C000) keeps the 2293-byte block
; ($C000-$C8F4) safely below HIMEM ($FC4A) and avoids collisions with Disk-ROM
; or expansion work areas at the top of RAM.
;
; NOTE FOR ADVANCED USERS:
; Free RAM for custom game variables begins immediately after NGN_VARS_EOF
; ($C8F5 upward) up to the stack / HIMEM boundary. You may adjust .ORG if
; your memory map requires a different Page 3 layout.
; ------------------------------------------------------------------------------

.ORG $C000
.INCLUDE "ngn/ngn_vars.asm"             ; 2293 bytes ($C000-$C8F4)



; ------------------------------------------------------------------------------
; ROM Format Directives
; ------------------------------------------------------------------------------

.PAGE 1                                 ; Select Page 1 ($4000-$7FFF) as ROM base
.ROM                                    ; Generate MSX ROM header ("AB" + vectors) at $4000
.SIZE 32                                ; Pad final ROM image to 32KB ($4000-$BFFF)
.db "NGN_TEMPLATE"                      ; Optional ASCII ROM signature at $4010 (12 bytes)

; Define program entry point (resolved in ngn/ngn_boot.asm)
.START PROGRAM_START_ADDRESS



;*******************************************************************************
; End of File
;*******************************************************************************
F_ROM_EOF:
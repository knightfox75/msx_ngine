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
;   Module: 32KB BASIC Binary Build Directives (.BIN)
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; Build Target Selection
; ------------------------------------------------------------------------------

OUTPUT_FORMAT = 1                       ; Select BASIC binary output format



; ------------------------------------------------------------------------------
; System Variables & RAM Pool Placement (Page 3: $C000-$FFFF)
; ------------------------------------------------------------------------------
; Placing variables at the base of Page 3 ($C000) keeps the 2293-byte block
; ($C000-$C8F4) safely below HIMEM ($FC4A) and away from Disk-ROM work areas
; (which typically push HIMEM down to $Dxxx-$E2xx when disk drives are attached).
;
; NOTE FOR ADVANCED USERS:
; If your project requires low Page 3 ($C000+) for large custom buffers or maps
; and targets tape/RAM-only MSX machines (without Disk-ROM), you may relocate
; this .ORG upward (e.g. $E380, leaving headroom up to $F380 for the stack).
; Always ensure (.ORG + 2293) stays safely below the lowest SP and HIMEM.
; ------------------------------------------------------------------------------

.ORG $C000
.INCLUDE "ngn/ngn_vars.asm"             ; 2293 bytes ($C000-$C8F4)



; ------------------------------------------------------------------------------
; Binary Format Directives
; ------------------------------------------------------------------------------

.PAGE 2                                 ; Select Page 2 ($8000-$BFFF) for program code/data
.BASIC                                  ; Generate BLOADable MSX-BASIC binary (.BIN)

; Define program entry point (resolved in ngn/ngn_boot.asm)
.START PROGRAM_START_ADDRESS



;*******************************************************************************
; End of File
;*******************************************************************************
F_BINARY_EOF:
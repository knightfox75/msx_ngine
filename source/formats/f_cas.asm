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
;   Module: 32KB BASIC Cassette Build Directives (.BIN, .CAS, and .WAV)
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; Build Target Selection
; ------------------------------------------------------------------------------

OUTPUT_FORMAT = 4                       ; Select cassette (.CAS / .WAV) output format



; ------------------------------------------------------------------------------
; System Variables & RAM Pool Placement (Page 3: $C000-$FFFF)
; ------------------------------------------------------------------------------
; Placing variables at the base of Page 3 ($C000) keeps the 2293-byte block
; ($C000-$C8F4) safely below HIMEM ($FC4A) and away from Disk-ROM work areas
; (important even for tape targets when tested on real hardware or emulators
; that have a disk controller attached).
;
; NOTE FOR ADVANCED USERS:
; If your project targets tape-only machines (no Disk-ROM) and needs low Page 3
; ($C000+) for large custom buffers, you may relocate this .ORG upward (e.g.
; $E380, leaving headroom up to $F380 for the stack). Always ensure
; (.ORG + 2293) remains safely below the lowest SP and HIMEM.
; ------------------------------------------------------------------------------

.ORG $C000
.INCLUDE "ngn/ngn_vars.asm"             ; 2293 bytes ($C000-$C8F4)



; ------------------------------------------------------------------------------
; Cassette Format Directives
; ------------------------------------------------------------------------------

.PAGE 2                                 ; Select Page 2 ($8000-$BFFF) for program code/data
.BASIC                                  ; Generate BLOADable MSX-BASIC binary (.BIN)
.CAS                                    ; Generate MSX cassette image (.CAS)
.WAV                                    ; Generate cassette audio file (.WAV)

; Define program entry point (resolved in ngn/ngn_boot.asm)
.START PROGRAM_START_ADDRESS



;*******************************************************************************
; End of File
;*******************************************************************************
F_CAS_EOF:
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
;   Module: System, VDP, Hardware Ports, and HID Constants
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; VDP Registers & VRAM Layout (MSX1 / SCREEN 2 Defaults)
; ------------------------------------------------------------------------------

; VDP Register Mirrors in System RAM
NGN_VDPR0               .EQU    $F3DF   ; VDP Register 0 mirror (RG0SAV)
NGN_VDPR1               .EQU    $F3E0   ; VDP Register 1 mirror (RG1SAV)

; SCREEN 2 VRAM Base Addresses
NGN_CHRTBL              .EQU    $0000   ; Background pattern generator table (6144 bytes)
NGN_NAMTBL              .EQU    $1800   ; Background pattern name table (768 bytes)
NGN_SPRATR              .EQU    $1B00   ; Sprite attribute table (128 bytes)
NGN_CLRTBL              .EQU    $2000   ; Background color table (6144 bytes)
NGN_SPRTBL              .EQU    $3800   ; Sprite pattern generator table (2048 bytes)

; Sprite System Constants
NGN_SPRITE_MAX_COUNT    .EQU    32      ; Hardware sprite limit
NGN_SPRITE_HIDDEN_Y     .EQU    $D0     ; Y coordinate that hides sprites (MSX1 / SCREEN 1-3)
NGN_SPRITE_OFFSCREEN_Y  .EQU    $E0     ; Off-screen Y without terminating subsequent sprites

; Default Text / Screen Colors (BIOS RAM)
NGN_COLOR_ADDR          .EQU    $F3E9   ; FORCLR ($F3E9), BAKCLR ($F3EA), BDRCLR ($F3EB)



; ------------------------------------------------------------------------------
; MSX BIOS System Work Area Addresses
; ------------------------------------------------------------------------------

NGN_SYS_LINL40          .EQU    $F3AE   ; Screen 0 column width (1-40 MSX1, 1-80 MSX2)
NGN_SYS_LINL32          .EQU    $F3AF   ; Screen 1 column width (1-32)
NGN_SYS_CLIKSW          .EQU    $F3DB   ; Keyboard click sound switch (0 = Off, 1 = On)
NGN_SYS_HIMEM           .EQU    $FC4A   ; Top address of available RAM
NGN_SYS_JIFFY           .EQU    $FC9E   ; 16-bit VDP frame counter
NGN_SYS_SCRMOD          .EQU    $FCAF   ; Current BIOS screen mode
NGN_SYS_EXPTBL          .EQU    $FCC1   ; Expanded slot flags table (4 bytes, slots 0-3)
NGN_SYS_SLTTBL          .EQU    $FCC5   ; Subslot register mirror table (4 bytes, slots 0-3)
NGN_SYS_H_KEYI          .EQU    $FD9A   ; Interrupt entry hook (5 bytes)
NGN_SYS_H_TIMI          .EQU    $FD9F   ; VSYNC timer interrupt hook (5 bytes)
NGN_SYS_H_STKE          .EQU    $FEDA   ; Stack initialization / post-boot hook (5 bytes)



; ------------------------------------------------------------------------------
; Hardware I/O Ports
; ------------------------------------------------------------------------------

; TMS9918A / V9938 / V9958 VDP Ports
NGN_PORT_VDP_DATA       .EQU    $98     ; VDP VRAM data read/write port
NGN_PORT_VDP_CTRL       .EQU    $99     ; VDP register write / status read port

; AY-3-8910 / YM2149 PSG Ports
NGN_PORT_PSG_ADDR       .EQU    $A0     ; PSG register select port
NGN_PORT_PSG_WRITE      .EQU    $A1     ; PSG data write port
NGN_PORT_PSG_READ       .EQU    $A2     ; PSG data read port

; 8255 PPI Ports
NGN_PORT_PPI_SLOT       .EQU    $A8     ; Primary slot selection register
NGN_PORT_PPI_KBD_IN     .EQU    $A9     ; Keyboard matrix column read port
NGN_PORT_PPI_CTRL       .EQU    $AA     ; Keyboard row select / LED / cassette / click
NGN_PORT_PPI_CFG        .EQU    $AB     ; PPI mode control port



; ------------------------------------------------------------------------------
; HID Devices (Keyboard & Joystick)
; ------------------------------------------------------------------------------

NGN_TOTAL_KEYS          .EQU    89      ; 88 matrix keys + NGN_KEY_ANY
NGN_KBD_ROWS            .EQU    11      ; Number of keyboard matrix rows (0-10)
NGN_TOTAL_JOYKEYS       .EQU    12      ; 6 inputs x 2 joystick ports

; Individual State Bitmasks (applied to NGN_KEY_* and NGN_JOY*)
NGN_KEY_STATE_HELD      .EQU    1       ; Bit 0: Currently held down
NGN_KEY_STATE_PRESS     .EQU    2       ; Bit 1: Newly pressed on this frame
NGN_KEY_STATE_UP        .EQU    4       ; Bit 2: Newly released on this frame
NGN_KEY_STATE_LAST      .EQU    8       ; Bit 3: Held on the previous frame (internal)

; Precomputed State Byte Values
NGN_INPUT_IDLE          .EQU    $00     ; 0000b: Not pressed
NGN_INPUT_RELEASED      .EQU    NGN_KEY_STATE_UP                                        ; 0100b ($04)
NGN_INPUT_HELD          .EQU    NGN_KEY_STATE_LAST + NGN_KEY_STATE_HELD                 ; 1001b ($09)
NGN_INPUT_PRESSED       .EQU    NGN_KEY_STATE_LAST + NGN_KEY_STATE_PRESS + NGN_KEY_STATE_HELD ; 1011b ($0B)



; ------------------------------------------------------------------------------
; Memory Pool Configuration
; ------------------------------------------------------------------------------

NGN_RAM_BUFFER_SIZE     .EQU    2048    ; General-purpose decompression/transfer pool (bytes)



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_CONSTS_EOF:
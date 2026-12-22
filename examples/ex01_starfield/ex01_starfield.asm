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
;   Example 01: Salamander-Style 3D Starfield (32 Sprites + Cycling Intro Texts)
;   Build from repo root: asmsx ex01_starfield.asm ex01_starfield.rom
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
; Example 01 User Variables in Free Page 3 RAM (after NGN_VARS_EOF: $C8F5+)
; ------------------------------------------------------------------------------
; Star entry layout (8 bytes x 32 stars = 256 bytes):
;   +0: X_lo    +1: X_hi (0..255)
;   +2: Y_lo    +3: Y_hi (0..191)
;   +4: VX_lo   +5: VX_hi (signed 8.8)
;   +6: VY_lo   +7: VY_hi (signed 8.8)
; ------------------------------------------------------------------------------

STAR_COUNT              .EQU    32
STAR_ENTRY_SIZE         .EQU    8
STAR_CENTER_X           .EQU    128
STAR_CENTER_Y           .EQU    96
STAR_TEXT_DURATION      .EQU    180     ; Frames per intro message (~3s at 60Hz)

STAR_TABLE              .EQU    NGN_VARS_EOF
STAR_TEXT_TIMER         .EQU    NGN_VARS_EOF + (STAR_COUNT * STAR_ENTRY_SIZE)
STAR_TEXT_INDEX         .EQU    STAR_TEXT_TIMER + 1
STAR_FRAME_TICK         .EQU    STAR_TEXT_INDEX + 1
STAR_CUR_SLOT           .EQU    STAR_FRAME_TICK + 1



; ------------------------------------------------------------------------------
; FUNCTION_MAIN — Application Entry Point
; ------------------------------------------------------------------------------
; Purpose:
;   Initializes N'gine in SCREEN 1, uploads ZX0 star sprite patterns, seeds
;   and warms up all 32 stars into a full 3D tunnel, displays cycling intro
;   messages in the screen center, and exits when any key is pressed.
;
; Modifies:
;   AF, BC, DE, HL, IX
; ------------------------------------------------------------------------------

FUNCTION_MAIN:

    call NGN_START

    ; Configure SCREEN 1 (32x24): White FG ($0F), Black BG ($01), Black Border ($01)
    ld bc, $0F01
    ld de, $0120
    call NGN_SCREEN_SET_MODE_1

    call DISSCR                         ; Blank screen during initial VRAM setup
    call NGN_TEXT_CLS
    call NGN_SPRITE_MODE_8x8
    call NGN_SPRITE_RESET

    ; Upload 4 ZX0-compressed 8x8 star patterns into VRAM SPRTBL ($3800)
    ld hl, STAR_SPRITE_ZX0
    ld b, 0
    call NGN_SPRITE_LOAD_DATA_ZX0

    ; Initialize 32 stars and pre-advance them so the 3D field starts populated
    call EX01_INIT_STARFIELD

    ; Initialize cycling text state and draw first message
    xor a
    ld [STAR_TEXT_INDEX], a
    ld [STAR_FRAME_TICK], a
    ld a, STAR_TEXT_DURATION
    ld [STAR_TEXT_TIMER], a
    call EX01_DRAW_TEXT

    call NGN_SPRITE_UPDATE              ; Upload initial sprite positions to VRAM
    call ENASCR                         ; Enable display


    ; Main 50/60 Hz VSYNC-synchronized loop
    @@MAIN_LOOP:
        call NGN_SYSTEM_WAIT_VSYNC
        call NGN_SPRITE_UPDATE          ; Commit previous frame's star attributes

        ; Update cycling intro message timer during VBLANK
        ld hl, STAR_TEXT_TIMER
        dec [hl]
        jr nz, @@SKIP_TEXT_CYCLE
        ld [hl], STAR_TEXT_DURATION
        ld a, [STAR_TEXT_INDEX]
        inc a
        and $03                         ; Cycle 0 -> 1 -> 2 -> 3 -> 0
        ld [STAR_TEXT_INDEX], a
        call EX01_DRAW_TEXT

        @@SKIP_TEXT_CYCLE:
        ; Advance frame tick and update all 32 stars
        ld hl, STAR_FRAME_TICK
        inc [hl]
        call EX01_UPDATE_STARFIELD

        ; Exit on any new key press
        call NGN_KEYBOARD_READ
        ld a, [NGN_KEY_ANY]
        and NGN_KEY_STATE_PRESS
        jr nz, FUNCTION_EXIT

        jr @@MAIN_LOOP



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
; EX01_INIT_STARFIELD
; ------------------------------------------------------------------------------
; Purpose:
;   Spawns all 32 stars near the center and runs a warm-up pass so stars are
;   already distributed across depth on frame 0.
;
; Modifies:
;   AF, BC, DE, HL, IX
; ------------------------------------------------------------------------------

EX01_INIT_STARFIELD:

    ld ix, STAR_TABLE
    ld b, STAR_COUNT
    @@SPAWN_LOOP:
        push bc
        call EX01_SPAWN_STAR
        pop bc
        ld de, STAR_ENTRY_SIZE
        add ix, de
        djnz @@SPAWN_LOOP

    ; Warm up 48 simulation steps (accelerating every 4th tick)
    ld b, 48
    @@WARMUP_LOOP:
        push bc
        ld hl, STAR_FRAME_TICK
        inc [hl]
        call EX01_UPDATE_STARFIELD
        pop bc
        djnz @@WARMUP_LOOP

    ret



; ------------------------------------------------------------------------------
; EX01_SPAWN_STAR
; ------------------------------------------------------------------------------
; Purpose:
;   Initializes one star entry at [IX] at the center of the screen with a
;   random radial velocity vector scaled x3 from STAR_DIR_TABLE.
;
; Input:
;   IX = Pointer to 8-byte star entry in STAR_TABLE
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

EX01_SPAWN_STAR:

    ; Place star at (STAR_CENTER_X, STAR_CENTER_Y)
    xor a
    ld [ix + 0], a                      ; X_lo = 0
    ld [ix + 1], STAR_CENTER_X          ; X_hi = 128
    ld [ix + 2], a                      ; Y_lo = 0
    ld [ix + 3], STAR_CENTER_Y          ; Y_hi = 96

    ; Pick random direction index (0..31)
    call NGN_SYSTEM_RANDOM_NUMBER
    and $1F
    add a, a                            ; * 2 bytes per vector
    ld e, a
    ld d, 0
    ld hl, STAR_DIR_TABLE
    add hl, de

    ; Load DX, multiply x3 (range -96..+96), sign-extend to 16-bit VX
    ld a, [hl]
    inc hl
    ld c, [hl]                          ; Save DY in C
    ld e, a
    add a, a
    add a, e                            ; A = DX * 3
    call EX01_SIGN_EXTEND_A
    ld [ix + 4], e                      ; VX_lo
    ld [ix + 5], d                      ; VX_hi

    ; Load DY, multiply x3 (range -96..+96), sign-extend to 16-bit VY
    ld a, c
    ld e, a
    add a, a
    add a, e                            ; A = DY * 3
    call EX01_SIGN_EXTEND_A
    ld [ix + 6], e                      ; VY_lo
    ld [ix + 7], d                      ; VY_hi

    ret



; ------------------------------------------------------------------------------
; EX01_SIGN_EXTEND_A
; ------------------------------------------------------------------------------
; Purpose:
;   Sign-extends signed 8-bit A into signed 16-bit DE.
;
; Input:
;   A = Signed 8-bit value
;
; Output:
;   DE = Sign-extended 16-bit value
;
; Modifies:
;   DE
; ------------------------------------------------------------------------------

EX01_SIGN_EXTEND_A:

    ld d, 0
    bit 7, a
    jr z, @@POS
    dec d                               ; D = $FF for negative values
    @@POS:
    ld e, a
    ret



; ------------------------------------------------------------------------------
; EX01_UPDATE_STARFIELD
; ------------------------------------------------------------------------------
; Purpose:
;   Advances all 32 stars by their velocity, applies 3D perspective acceleration
;   every 4th frame, respawns out-of-bounds stars, and updates pattern/color
;   in the NGN_SPRITE_00..31 RAM shadow buffer based on radial distance.
;
; Modifies:
;   AF, BC, DE, HL, IX
; ------------------------------------------------------------------------------

EX01_UPDATE_STARFIELD:

    xor a
    ld [STAR_CUR_SLOT], a
    ld ix, STAR_TABLE

    @@STAR_LOOP:
        ; Update X = X + VX (16-bit signed velocity check)
        ld l, [ix + 0]
        ld h, [ix + 1]
        ld e, [ix + 4]
        ld d, [ix + 5]
        add hl, de
        bit 7, d
        jr nz, @@X_NEG
        jr c, @@DO_RESPAWN              ; Positive VX crossed > 255
        jr @@X_OK
        @@X_NEG:
        jr nc, @@DO_RESPAWN             ; Negative VX crossed < 0
        @@X_OK:
        ld [ix + 0], l
        ld [ix + 1], h

        ; Update Y = Y + VY (16-bit signed velocity + 192-line check)
        ld l, [ix + 2]
        ld h, [ix + 3]
        ld e, [ix + 6]
        ld d, [ix + 7]
        add hl, de
        bit 7, d
        jr nz, @@Y_NEG
        jr c, @@DO_RESPAWN              ; Positive VY crossed > 255
        jr @@Y_RANGE_CHECK
        @@Y_NEG:
        jr nc, @@DO_RESPAWN             ; Negative VY crossed < 0
        @@Y_RANGE_CHECK:
        ld a, h
        cp 192
        jr nc, @@DO_RESPAWN             ; Y >= 192 is off-screen
        ld [ix + 2], l
        ld [ix + 3], h

        ; Apply 3D radial acceleration every 4th frame: V += (V >>> 3)
        ld a, [STAR_FRAME_TICK]
        and $03
        jr nz, @@COMPUTE_SPRITE

        ; Accelerate VX
        ld l, [ix + 4]
        ld h, [ix + 5]
        call EX01_ACCEL_HL
        ld [ix + 4], l
        ld [ix + 5], h

        ; Accelerate VY
        ld l, [ix + 6]
        ld h, [ix + 7]
        call EX01_ACCEL_HL
        ld [ix + 6], l
        ld [ix + 7], h
        jr @@COMPUTE_SPRITE

        @@DO_RESPAWN:
        call EX01_SPAWN_STAR

        @@COMPUTE_SPRITE:
        ; Compute Manhattan distance |X - 128| + |Y - 96| (range 0..224)
        ld a, [ix + 1]
        sub STAR_CENTER_X
        jr nc, @@DX_ABS
        neg
        @@DX_ABS:
        ld b, a

        ld a, [ix + 3]
        sub STAR_CENTER_Y
        jr nc, @@DY_ABS
        neg
        @@DY_ABS:
        add a, b                        ; A = total Manhattan distance (0..224)

        ; Select pattern (B) and color (C) by depth tier
        cp 24
        jr c, @@TIER_0
        cp 56
        jr c, @@TIER_1
        cp 96
        jr c, @@TIER_2

        ; Tier 3 (closest): 5x5 flare, White (15)
        ld bc, $030F
        jr @@WRITE_SHADOW

        @@TIER_0:
        ; Tier 0 (farthest): 1x1 pixel, Dark Blue (4)
        ld bc, $0004
        jr @@WRITE_SHADOW

        @@TIER_1:
        ; Tier 1 (mid-far): 2x2 pixel, Light Blue (5)
        ld bc, $0105
        jr @@WRITE_SHADOW

        @@TIER_2:
        ; Tier 2 (mid-near): 3x3 cross, Cyan (7)
        ld bc, $0207

        @@WRITE_SHADOW:
        ld a, [STAR_CUR_SLOT]
        call NGN_SPRITE_GET_PTR         ; HL = NGN_SPRITE_XX (preserves BC)
        ld a, [ix + 3]
        ld [hl], a                      ; +0: Y
        inc hl
        ld a, [ix + 1]
        ld [hl], a                      ; +1: X
        inc hl
        ld [hl], b                      ; +2: Star pattern (0..3)
        inc hl
        ld [hl], c                      ; +3: Depth color

        ; Advance to next star entry
        ld de, STAR_ENTRY_SIZE
        add ix, de
        ld hl, STAR_CUR_SLOT
        inc [hl]
        ld a, [hl]
        cp STAR_COUNT
        jp nz, @@STAR_LOOP

    ret



; ------------------------------------------------------------------------------
; EX01_ACCEL_HL
; ------------------------------------------------------------------------------
; Purpose:
;   Adds 1/8th of signed 16-bit HL to itself: HL = HL + (HL >>> 3).
;
; Input:
;   HL = Signed 16-bit velocity
;
; Output:
;   HL = Accelerated velocity
;
; Modifies:
;   AF, DE, HL
; ------------------------------------------------------------------------------

EX01_ACCEL_HL:

    ld d, h
    ld e, l
    sra d
    rr e
    sra d
    rr e
    sra d
    rr e                                ; DE = HL >>> 3
    add hl, de
    ret



; ------------------------------------------------------------------------------
; EX01_DRAW_TEXT
; ------------------------------------------------------------------------------
; Purpose:
;   Prints the 2-line centered intro message indicated by STAR_TEXT_INDEX
;   at 1-based SCREEN 1 coordinates (7, 11) and (7, 12).
;
; Modifies:
;   AF, BC, DE, HL
; ------------------------------------------------------------------------------

EX01_DRAW_TEXT:

    ; Look up Line 1 and Line 2 pointers (index * 4)
    ld a, [STAR_TEXT_INDEX]
    add a, a
    add a, a
    ld e, a
    ld d, 0
    ld hl, STAR_TEXT_PTRS
    add hl, de

    ld e, [hl]
    inc hl
    ld d, [hl]                          ; DE = Line 1 pointer
    inc hl
    ld c, [hl]
    inc hl
    ld b, [hl]                          ; BC = Line 2 pointer

    push bc
    push de
    ld hl, $070B                        ; X=7, Y=11 (1-based)
    call NGN_TEXT_POSITION
    pop hl
    call NGN_TEXT_PRINT

    ld hl, $070C                        ; X=7, Y=12 (1-based)
    call NGN_TEXT_POSITION
    pop hl
    jp NGN_TEXT_PRINT



; ------------------------------------------------------------------------------
; N'gine Runtime Library & Example Data
; ------------------------------------------------------------------------------

.INCLUDE "ngn/ngn.asm"
.INCLUDE "data/ex01_starfield_data.asm"



;*******************************************************************************
; End of File
;*******************************************************************************
EX01_STARFIELD_EOF:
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
;   Module: PSG (AY-3-8910 / YM2149) Sound & Joystick Port Access
;
;*******************************************************************************



; ------------------------------------------------------------------------------
; PSG Register Map Reference ($A0 = Select, $A1 = Write, $A2 = Read)
; ------------------------------------------------------------------------------
; Reg | Function            | B7       | B6       | B5      | B4      | B3  | B2  | B1  | B0
; ----+---------------------+----------+----------+---------+---------+-----+-----+-----+----
; R0  | Channel A Period Lo | pa7      | pa6      | pa5     | pa4     | pa3 | pa2 | pa1 | pa0
; R1  | Channel A Period Hi | -        | -        | -       | -       | paB | paA | pa9 | pa8
; R2  | Channel B Period Lo | pb7      | pb6      | pb5     | pb4     | pb3 | pb2 | pb1 | pb0
; R3  | Channel B Period Hi | -        | -        | -       | -       | pbB | pbA | pb9 | pb8
; R4  | Channel C Period Lo | pc7      | pc6      | pc5     | pc4     | pc3 | pc2 | pc1 | pc0
; R5  | Channel C Period Hi | -        | -        | -       | -       | pcB | pcA | pc9 | pc8
; R6  | Noise Period        | -        | -        | -       | n4      | n3  | n2  | n1  | n0
; R7  | Mixer / I/O Enable  | PortBDir | PortADir | CNoise  | BNoise  | ANoise | CTone | BTone | ATone
; R8  | Channel A Volume    | -        | -        | -       | AMode   | va3 | va2 | va1 | va0
; R9  | Channel B Volume    | -        | -        | -       | BMode   | vb3 | vb2 | vb1 | vb0
; R10 | Channel C Volume    | -        | -        | -       | CMode   | vc3 | vc2 | vc1 | vc0
; R11 | Envelope Period Lo  | ep7      | ep6      | ep5     | ep4     | ep3 | ep2 | ep1 | ep0
; R12 | Envelope Period Hi  | epF      | epE      | epD     | epC     | epB | epA | ep9 | ep8
; R13 | Envelope Wave Shape | -        | -        | -       | -       | es3 | es2 | es1 | es0
; R14 | I/O Port A (Input)  | CasIn    | KbdMode  | JoyTrgB | JoyTrgA | JoyR| JoyL| JoyD| JoyU
; R15 | I/O Port B (Output) | KanaLED  | JoySel   | Pulse2  | Pulse1  | 1   | 1   | 1   | 1
;
; HARDWARE SAFETY NOTE:
; On MSX, PSG Register 7 MUST keep Bit 6 = 0 (Port A as input) and Bit 7 = 1
; (Port B as output). Reversing these bits can short-circuit active I/O lines
; and permanently damage the hardware.
; ------------------------------------------------------------------------------



; ------------------------------------------------------------------------------
; NGN_PSG_COMMAND
; ------------------------------------------------------------------------------
; Purpose:
;   Writes a single byte to the specified PSG register with interrupts
;   temporarily disabled to prevent BIOS/VDP interrupt clashes on port $A0.
;
; Input:
;   B = PSG register number (0-15)
;   C = Data byte to write
;
; Output:
;   None
;
; Modifies:
;   AF
;
; Notes:
;   - Masks register index to 0-15 and automatically enforces Bit 7 = 1 /
;     Bit 6 = 0 when writing to Register 7 (Port B output, Port A input).
;   - Leaves interrupts enabled (EI).
; ------------------------------------------------------------------------------

NGN_PSG_COMMAND:

    di
    ld a, b
    and $0F                             ; Clamp register index to valid PSG range (0-15)
    out [NGN_PORT_PSG_ADDR], a          ; Select PSG register
    cp 7                                ; Register 7 controls PSG I/O port direction
    ld a, c                             ; Preserves Z flag from CP 7
    jr nz, @@WRITE_DATA
    and $BF                             ; Enforce Bit 6 = 0 (Port A as input)
    or $80                              ; Enforce Bit 7 = 1 (Port B as output)

    @@WRITE_DATA:
    out [NGN_PORT_PSG_WRITE], a         ; Write data byte
    ei
    ret



; ------------------------------------------------------------------------------
; NGN_PSG_INIT
; ------------------------------------------------------------------------------
; Purpose:
;   Resets PSG sound registers (R0-R13): silences channels A, B, and C
;   (volume = 0), clears periods, noise, and envelope registers, disables
;   noise on all channels, and enables tone output on channels A, B, and C
;   with safe MSX I/O direction bits (R7 = $B8).
;
; Input:
;   None
;
; Output:
;   None
;
; Modifies:
;   AF, BC
;
; Notes:
;   - Leaves R14 and R15 untouched.
;   - Leaves interrupts enabled (EI).
; ------------------------------------------------------------------------------

NGN_PSG_INIT:

    di

    ld b, 14                            ; Initialize registers R0 through R13
    ld c, 0
    @@INIT_LOOP:
        ld a, c
        out [NGN_PORT_PSG_ADDR], a      ; Select register C
        cp 7
        ld a, 0                         ; Preserves Z flag from CP 7
        jr nz, @@WRITE_REG
        ld a, $B8                       ; R7: PortB=Out(1), PortA=In(0), Noise off, Tone A/B/C on
        @@WRITE_REG:
        out [NGN_PORT_PSG_WRITE], a
        inc c
        djnz @@INIT_LOOP

    ei
    ret



; ------------------------------------------------------------------------------
; NGN_PSG_READ_JOY1
; ------------------------------------------------------------------------------
; Purpose:
;   Reads MSX Joystick Port 1 via PSG registers R15/R14 and updates
;   NGN_JOY1_UP through NGN_JOY1_TG2 with 4-bit edge/held state flags.
;
; Input:
;   None
;
; Output:
;   Updates NGN_JOY1_UP, NGN_JOY1_DOWN, NGN_JOY1_LEFT, NGN_JOY1_RIGHT,
;   NGN_JOY1_TG1, and NGN_JOY1_TG2 using NGN_KEY_STATE_* bitmasks.
;
; Modifies:
;   AF, BC, HL
;
; Notes:
;   - Preserves bit 7 of PSG R15 (Kana LED state).
;   - Leaves interrupts enabled (EI).
; ------------------------------------------------------------------------------

NGN_PSG_READ_JOY1:

    di
    ld a, 15                            ; Select PSG R15 (I/O Port B)
    out [NGN_PORT_PSG_ADDR], a
    in a, [NGN_PORT_PSG_READ]           ; Read current R15
    and $80                             ; Preserve Kana LED (Bit 7)
    or $0F                              ; Select Joystick 1 (Bit 6 = 0, Pulse=0, Pins 6/7=high/idle)
    out [NGN_PORT_PSG_WRITE], a

    ld a, 14                            ; Select PSG R14 (I/O Port A)
    out [NGN_PORT_PSG_ADDR], a
    in a, [NGN_PORT_PSG_READ]           ; C = active-low port 1 state
    ld c, a
    ei

    ld hl, NGN_JOY1_UP
    jr @@UPDATE_JOY_PORT



; ------------------------------------------------------------------------------
; NGN_PSG_READ_JOY2
; ------------------------------------------------------------------------------
; Purpose:
;   Reads MSX Joystick Port 2 via PSG registers R15/R14 and updates
;   NGN_JOY2_UP through NGN_JOY2_TG2 with 4-bit edge/held state flags.
;
; Input:
;   None
;
; Output:
;   Updates NGN_JOY2_UP, NGN_JOY2_DOWN, NGN_JOY2_LEFT, NGN_JOY2_RIGHT,
;   NGN_JOY2_TG1, and NGN_JOY2_TG2 using NGN_KEY_STATE_* bitmasks.
;
; Modifies:
;   AF, BC, HL
;
; Notes:
;   - Preserves bit 7 of PSG R15 (Kana LED state).
;   - Leaves interrupts enabled (EI).
; ------------------------------------------------------------------------------

NGN_PSG_READ_JOY2:

    di
    ld a, 15                            ; Select PSG R15 (I/O Port B)
    out [NGN_PORT_PSG_ADDR], a
    in a, [NGN_PORT_PSG_READ]           ; Read current R15
    and $80                             ; Preserve Kana LED (Bit 7)
    or $4F                              ; Select Joystick 2 (Bit 6 = 1, Pulse=0, Pins 6/7=high/idle)
    out [NGN_PORT_PSG_WRITE], a

    ld a, 14                            ; Select PSG R14 (I/O Port A)
    out [NGN_PORT_PSG_ADDR], a
    in a, [NGN_PORT_PSG_READ]           ; C = active-low port 2 state
    ld c, a
    ei

    ld hl, NGN_JOY2_UP
    ; Fall through to @@UPDATE_JOY_PORT



; ------------------------------------------------------------------------------
; @@UPDATE_JOY_PORT (Internal Helper)
; ------------------------------------------------------------------------------
; Purpose:
;   Iterates over bits 0..5 of C (UP, DOWN, LEFT, RIGHT, TG1, TG2) and
;   updates the 6 consecutive state bytes starting at HL.
;
; Input:
;   HL = Base address (NGN_JOY1_UP or NGN_JOY2_UP)
;   C  = Raw active-low R14 byte
;
; Modifies:
;   AF, B, HL
; ------------------------------------------------------------------------------

@@UPDATE_JOY_PORT:

    ld b, $01                           ; Start with Bit 0 (UP)
    @@JOY_BIT_LOOP:
        call @@GET_KEY
        inc hl
        sla b                           ; Shift bitmask: 1 -> 2 -> 4 -> 8 -> 16 -> 32 -> 64
        bit 6, b                        ; Stop after Bit 5 (TG2)
        jr z, @@JOY_BIT_LOOP
    ret



; ------------------------------------------------------------------------------
; @@GET_KEY (Internal Helper)
; ------------------------------------------------------------------------------
; Purpose:
;   Computes the 4-bit state machine [LAST][UP][PRESS][HELD] for one input bit.
;
; Input:
;   HL = Address of input state byte
;   B  = Bitmask to test inside C
;   C  = Raw active-low port byte (0 = pressed, 1 = released)
;
; Modifies:
;   AF, [HL]
; ------------------------------------------------------------------------------

@@GET_KEY:

    ld a, c
    and b
    jr z, @@KEY_HELD                    ; Active-low: 0 means pressed

    ; Input is currently released
    ld a, [hl]
    and NGN_KEY_STATE_LAST
    jr z, @@NO_KEY
    ld [hl], NGN_INPUT_RELEASED         ; Transitioned from held -> released (0100b)
    ret

    @@NO_KEY:
    ld [hl], NGN_INPUT_IDLE             ; Remained released (0000b)
    ret

    ; Input is currently pressed
    @@KEY_HELD:
    ld a, [hl]
    and NGN_KEY_STATE_LAST
    jr z, @@KEY_PRESS
    ld [hl], NGN_INPUT_HELD             ; Remained held (1001b)
    ret

    @@KEY_PRESS:
    ld [hl], NGN_INPUT_PRESSED          ; Newly pressed on this frame (1011b)
    ret



;*******************************************************************************
; End of File
;*******************************************************************************
NGN_PSG_EOF:
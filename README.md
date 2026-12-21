# N'gine for MSX (Z80 Assembly)

**Version 1.0.0** · **MIT License** · **asMSX 1.2+**

> 🌐 [Leer en Español](README.es.md) · 📖 [Online Manual & API Reference](https://msx-ngine.nightfoxandco.com/)

A lightweight, low-level Z80 runtime library and project template for **MSX / MSX2 / MSX2+ / MSX turbo R** homebrew development, designed for **asMSX 1.2 or higher**.

---

## Features

* **Multi-Target Builds:** Build 32KB ROM cartridges (`.ROM`), BASIC BLOADable binaries (`.BIN`), or cassette images with audio (`.CAS` / `.WAV`) from the same codebase.
* **Safe ROM Bootstrap (`ngn_boot.asm`):** Automatic Page 1 Slot ID detection (`ExxxSSPP`), `H.STKE` inter-slot trampoline, mirror-safe `INIT` guard, `SP` relocation to `HIMEM`, and Page 2 mapping via `ENASLT`.
* **Non-Destructive VSYNC Synchronization (`ngn_system.asm`):** Chained `H.TIMI` (`$FD9F`) VBLANK handler that preserves prior 5-byte hooks and never clears VDP `S#0` inside `H.KEYI`, keeping `JIFFY` and BIOS timers functional.
* **Fast Atomic Keyboard & Joystick HID:**
  * 11-row keyboard matrix scanner (`1` port read per row, minimal `DI` window) updating 88 individual keys + `NGN_KEY_ANY`.
  * Dual PSG joystick port reader (`NGN_PSG_READ_JOY1` / `JOY2`) preserving the Kana LED state.
  * Unified 4-bit edge/hold state machine (`HELD`, `PRESS`, `UP`, `LAST`).
* **SCREEN 2 & Hardware Sprites:**
  * 9-stream ZX0 background loader (`NGN_BACKGROUND_CREATE_ZX0`) with empty-stream `LDIRVM` protection (`BC = 0` guard).
  * 32-sprite shadow RAM buffer (`NGN_SPRITE_00..31`), `8x8` / `16x16` (1x/2x) modes, $O(1)$ VRAM pattern slot address calculation, and fast `NGN_SPRITE_GET_PTR` / `POSITION` / `COLOR` / `HIDE` mutators.
* **ZX0 Compression & Math/Text Utilities:**
  * Standard 68-byte forward ZX0 decompressor (`dzx0_standard.asm` by Einar Saukas).
  * Right-aligned 5-digit `NGN_TEXT_PRINT_BCD`, Double Dabble 16-bit `NGN_TEXT_PRINT_INTEGER`, and 3-byte packed BCD arithmetic (`NGN_BCD_ADD` / `NGN_BCD_SUB`).
* **Full-Period 8-bit PRNG:** `seed * 5 + 17` LCG with bijective nibble whitening seeded with startup hardware entropy (`R ^ JIFFY`).

---

## Project Structure

```text
msx_ngine_template.asm     ; Root entry & build target selector
├── formats/
│   ├── f_rom.asm          ; 32KB ROM cartridge (.ROM)
│   ├── f_binary.asm       ; BASIC binary (.BIN)
│   └── f_cas.asm          ; Cassette image & audio (.CAS / .WAV)
├── ngn/
│   ├── ngn_consts.asm     ; System RAM, VDP/VRAM, I/O ports & HID constants
│   ├── ngn_vars.asm       ; 2293-byte system RAM & 2KB pool (.ORG $C000)
│   ├── ngn_boot.asm       ; Page 1 ROM H.STKE slot/stack bootstrap
│   ├── ngn.asm            ; Master runtime library include aggregator
│   ├── ngn_zx0.asm        ; ZX0 standard 68-byte decompressor
│   ├── ngn_system.asm     ; Startup wait, H.TIMI VSYNC hook & PRNG
│   ├── ngn_math.asm       ; 3-byte packed BCD addition/subtraction
│   ├── ngn_screen.asm     ; SCREEN 0-3 mode setup & function keys
│   ├── ngn_psg.asm        ; PSG register I/O & joystick port scanner
│   ├── ngn_keyboard.asm   ; Atomic 11-row keyboard matrix scanner
│   ├── ngn_background.asm ; SCREEN 2 ZX0 background loader
│   ├── ngn_sprite.asm     ; Hardware sprite management & ZX0 uploader
│   ├── ngn_text.asm       ; ASCII, BCD, 16-bit integer & cursor helpers
│   └── ngn_start.asm      ; Master NGN_START library initializer
├── prog/
│   └── main.asm           ; User application (FUNCTION_MAIN / FUNCTION_EXIT)
└── data/
    └── text.asm           ; Application text strings & binary/GFX data
```

---

## Requirements & Compilation

1. Install **[asMSX 1.2 or higher](https://github.com/Fubukimaru/asMSX)**.
2. Open `msx_ngine_template.asm` and uncomment **exactly one** format include:

```asm
;.INCLUDE "formats/f_binary.asm"        ; .BIN (Page 2, $8000)
.INCLUDE "formats/f_rom.asm"            ; .ROM (32KB, Page 1-2, $4000-$BFFF)
;.INCLUDE "formats/f_cas.asm"           ; .CAS + .WAV (Page 2, $8000)
```

3. Assemble from the repository root:

```bash
asmsx msx_ngine_template.asm output.rom
```

> **Important:** Keep `ngn_consts.asm` and `ngn_boot.asm` before user code/data in `msx_ngine_template.asm` so the ROM bootstrap code always resides in Page 1 (`$4000–$7FFF`).

---

## Memory Map Strategy (`.ORG $C000`)

All build formats unify N'gine's **2293-byte** RAM allocation (`$C000–$C8F4`) at the base of Page 3:

* **Why `$C000`?** On MSX machines with a Disk-ROM controller attached, `HIMEM` (`$FC4A`) is pushed down into `$Dxxx–$E2xx`. Placing variables at `$C000–$C8F4` prevents collisions with Disk-ROM work areas and stack space in both `.ROM` and `.BIN`/`.CAS` targets.
* **Custom Relocation:** Free user RAM begins at `$C8F5`. If a tape-only project needs low Page 3 for large custom buffers, you can adjust `.ORG` inside `formats/*.asm` (ensuring `.ORG + 2293` stays safely below `SP` and `HIMEM`).

---

## Asset Pipeline (MSX GFX Converter)

N'gine v1.0.0 pairs with **MSX GFX Converter (ZX0 / N'gine)** to convert graphics directly into asMSX data blocks:

* **SCREEN 2 Backgrounds (`256×192`):** Quantizes 8×1 slivers with attribute-clash detection, optionally deduplicates tiles per bank, and outputs 9 contiguous ZX0 streams (`CHR_0..2`, `CLR_0..2`, `NAM_0..2`) ready for `NGN_BACKGROUND_CREATE_ZX0`.
* **Hardware Sprites (`8×8` & `16×16`):** Extracts frames from strips or grids, packs 16×16 quadrants in MSX VDP order (**TL → BL → TR → BR**, 32 bytes/frame), and compresses with ZX0 for `NGN_SPRITE_LOAD_DATA_ZX0`.
* **Indexed BMP & Verification:** Supports 4bpp/8bpp indexed BMP files (standard MSX `1–15` and NightFox Photoshop `0–14 → 1–15` palettes), `.ASM` re-import (ZX0/Raw), and bit-exact ZX0 round-trip verification.

---

## Documentation

Full API reference (inputs, outputs, clobbered registers, hardware notes, HID key matrix, and Z80 examples) is available at:

👉 **[https://msx-ngine.nightfoxandco.com/](https://msx-ngine.nightfoxandco.com/)**

---

## Author & License

* **Author:** Cesar Rincon "NightFox"
* **Website:** [https://nightfoxandco.com](https://nightfoxandco.com)
* **Contact:** [contact@nightfoxandco.com](mailto:contact@nightfoxandco.com)
* **ZX0 Decompressor:** Standard 68-byte routine by Einar Saukas
* **License:** Distributed under the [MIT License](LICENSE).
# N'gine para MSX (Ensamblador Z80)

**Versión 1.0.0** · **Licencia MIT** · **asMSX 1.2+**

> 🌐 [Read in English](README.md) · 📖 [Manual Online y Referencia de API](https://msx-ngine.nightfoxandco.com/)

Librería ligera de bajo nivel en Z80 y plantilla de proyecto para desarrollo homebrew en **MSX / MSX2 / MSX2+ / MSX turbo R**, diseñada para **asMSX 1.2 o superior**.

---

## Características

* **Compilación Multi-Formato:** Genera cartuchos ROM de 32 KB (`.ROM`), binarios cargables desde BASIC (`.BIN`) o imágenes de cinta y audio (`.CAS` / `.WAV`) desde el mismo código fuente.
* **Arranque ROM Seguro (`ngn_boot.asm`):** Detección automática del Slot ID de Página 1 (`ExxxSSPP`), trampolín inter-slot en `H.STKE`, protección contra doble `INIT` en cartuchos espejados, reubicación de `SP` en `HIMEM` y mapeo de Página 2 vía `ENASLT`.
* **Sincronización VSYNC No Destructiva (`ngn_system.asm`):** Manejador VBLANK encadenado en `H.TIMI` (`$FD9F`) que preserva el hook anterior de 5 bytes y nunca lee `S#0` dentro de `H.KEYI`, manteniendo intactos `JIFFY` y los timers de la BIOS.
* **Teclado Atómico y Joysticks PSG:**
  * Escáner de matriz de 11 filas (`1` lectura de puerto por fila, ventana mínima de `DI`) actualizando 88 teclas individuales + `NGN_KEY_ANY`.
  * Lectura de puertos de joystick 1 y 2 vía PSG (`NGN_PSG_READ_JOY1` / `JOY2`) preservando el bit 7 del LED Kana.
  * Máquina de estados unificada de 4 bits (`HELD`, `PRESS`, `UP`, `LAST`).
* **SCREEN 2 y Sprites Hardware:**
  * Cargador de fondos ZX0 de 9 flujos (`NGN_BACKGROUND_CREATE_ZX0`) con protección frente a flujos vacíos en `LDIRVM` (`BC = 0`).
  * Buffer sombra en RAM de 32 sprites (`NGN_SPRITE_00..31`), modos `8x8` / `16x16` (1x/2x), cálculo $O(1)$ de direcciones en VRAM y mutadores rápidos `NGN_SPRITE_GET_PTR` / `POSITION` / `COLOR` / `HIDE`.
* **Compresión ZX0, Matemáticas BCD y Texto:**
  * Descompresor estándar ZX0 de 68 bytes (`dzx0_standard.asm` de Einar Saukas).
  * `NGN_TEXT_PRINT_BCD` de 5 dígitos alineado a la derecha, conversión `NGN_TEXT_PRINT_INTEGER` de 16 bits por *Double Dabble* y aritmética BCD empaquetada de 3 bytes (`NGN_BCD_ADD` / `NGN_BCD_SUB`).
* **PRNG de 8 bits de Período Completo:** LCG `seed * 5 + 17` con blanqueo biyectivo de nibbles e inicialización con entropía hardware (`R ^ JIFFY`).

---

## Estructura del Proyecto

```text
msx_ngine_template.asm     ; Punto de entrada y selector de formato
├── formats/
│   ├── f_rom.asm          ; Cartucho ROM de 32 KB (.ROM)
│   ├── f_binary.asm       ; Binario de BASIC (.BIN)
│   └── f_cas.asm          ; Imagen de cinta y audio (.CAS / .WAV)
├── ngn/
│   ├── ngn_consts.asm     ; Constantes de RAM sistema, VDP/VRAM, puertos e HID
│   ├── ngn_vars.asm       ; Bloque RAM de 2293 bytes y pool de 2 KB (.ORG $C000)
│   ├── ngn_boot.asm       ; Arranque de slot/pila vía H.STKE en Página 1
│   ├── ngn.asm            ; Agregador maestro de módulos runtime
│   ├── ngn_zx0.asm        ; Descompresor estándar ZX0 de 68 bytes
│   ├── ngn_system.asm     ; Espera de arranque, hook VSYNC H.TIMI y PRNG
│   ├── ngn_math.asm       ; Suma y resta BCD empaquetada de 3 bytes
│   ├── ngn_screen.asm     ; Modos SCREEN 0-3 y teclas de función
│   ├── ngn_psg.asm        ; E/S del PSG y lectura de joysticks
│   ├── ngn_keyboard.asm   ; Escáner atómico de teclado (11 filas)
│   ├── ngn_background.asm ; Cargador ZX0 de fondos SCREEN 2
│   ├── ngn_sprite.asm     ; Gestión de sprites y subida ZX0 a VRAM
│   ├── ngn_text.asm       ; Impresión ASCII, BCD, enteros 16-bit y cursor
│   └── ngn_start.asm      ; Inicializador maestro NGN_START
├── prog/
│   └── main.asm           ; Aplicación de usuario (FUNCTION_MAIN / FUNCTION_EXIT)
└── data/
    └── text.asm           ; Cadenas de texto y assets gráficos/binarios
```

---

## Requisitos y Compilación

1. Instala **[asMSX 1.2 o superior](https://github.com/Fubukimaru/asMSX)**.
2. Abre `msx_ngine_template.asm` y descomenta **exactamente un** archivo de formato:

```asm
;.INCLUDE "formats/f_binary.asm"        ; .BIN (Página 2, $8000)
.INCLUDE "formats/f_rom.asm"            ; .ROM (32 KB, Páginas 1-2, $4000-$BFFF)
;.INCLUDE "formats/f_cas.asm"           ; .CAS + .WAV (Página 2, $8000)
```

3. Ensambla desde la raíz del repositorio:

```bash
asmsx msx_ngine_template.asm output.rom
```

> **Importante:** Mantén `ngn_consts.asm` y `ngn_boot.asm` antes del código y datos de usuario en `msx_ngine_template.asm` para garantizar que el bootstrap ROM quede siempre dentro de la Página 1 (`$4000–$7FFF`).

---

## Mapa de Memoria (`.ORG $C000`)

Todos los formatos unifican la reserva de **2293 bytes** de N'gine (`$C000–$C8F4`) al inicio de la Página 3:

* **¿Por qué `$C000`?** En equipos MSX con controladora de disquete (Disk-ROM), `HIMEM` (`$FC4A`) desciende hacia `$Dxxx–$E2xx`. Ubicar las variables en `$C000–$C8F4` evita colisiones con áreas de trabajo de la Disk-ROM y con la pila tanto en `.ROM` como en `.BIN`/`.CAS`.
* **Reubicación personalizada:** La RAM libre para el usuario empieza en `$C8F5`. Si un proyecto exclusivo de cinta necesita la zona baja de Página 3 para buffers propios, puedes ajustar `.ORG` en `formats/*.asm` (asegurando que `.ORG + 2293` quede siempre por debajo de `SP` y `HIMEM`).

---

## Pipeline de Gráficos (MSX GFX Converter)

N'gine v1.0.0 se complementa con **MSX GFX Converter (ZX0 / N'gine)** para exportar gráficos directamente a bloques de datos `asMSX`:

* **Fondos SCREEN 2 (`256×192`):** Cuantiza tiras de 8×1 píxeles con detección de *attribute clash*, deduplicación opcional de tiles por banco y generación de 9 flujos ZX0 contiguos (`CHR_0..2`, `CLR_0..2`, `NAM_0..2`) listos para `NGN_BACKGROUND_CREATE_ZX0`.
* **Sprites Hardware (`8×8` y `16×16`):** Extrae fotogramas desde tiras o rejillas, empaqueta los cuadrantes 16×16 en orden VDP MSX (**TL → BL → TR → BR**, 32 bytes/frame) y comprime en ZX0 para `NGN_SPRITE_LOAD_DATA_ZX0`.
* **BMP Indexado y Verificación:** Soporta BMP indexados de 4bpp/8bpp (paleta MSX estándar `1–15` y paleta Photoshop NightFox `0–14 → 1–15`), reimportación de `.ASM` (ZX0/Raw) y verificación bit a bit frente a ZX0.

---

## Documentación

La referencia completa de la API (entradas, salidas, registros modificados, notas de hardware, matriz HID completa y ejemplos Z80) está disponible en:

👉 **[https://msx-ngine.nightfoxandco.com/](https://msx-ngine.nightfoxandco.com/)**

---

## Autor y Licencia

* **Autor:** Cesar Rincon "NightFox"
* **Web:** [https://nightfoxandco.com](https://nightfoxandco.com)
* **Contacto:** [contact@nightfoxandco.com](mailto:contact@nightfoxandco.com)
* **Descompresor ZX0:** Rutina estándar de 68 bytes por Einar Saukas
* **Licencia:** Distribuido bajo la [Licencia MIT](LICENSE).
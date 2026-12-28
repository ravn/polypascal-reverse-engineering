# PolyPascal-80 V3.10 (`org/PPAS.COM`) — Structural Map (Runtime, Monitor, Editor, Compiler)

Status: `VERIFIED-BINARY` against `org/PPAS.COM` (`28,416` bytes, loaded at `0x0100..0x7000`).

## 1. High-Level Memory Layout

| Load Range | Size (B) | Subsystem | Entry / Key Anchors |
|---|---:|---|---|
| `0100..1F00` | 7,680 | **Runtime library** | `0100: JP 1F01H`; `03AFH` inline-string print; `148` RTL entries in [rtl_tables.py](file:///Users/ravn/work/polypascal80-ghidra/tp3-decompiler/tpdecomp/rtl_tables.py) |
| `1F01..20CF` | 463 | **System entry & config constants** | `1F01: JP 20D0H`; `2025`: `'WORK    PASPASBAKCOMCHN'` |
| `20D0..2B87` | 2,744 | **Monitor / Interactive shell** | `20D0`: startup (`INITCHARIO`, cmdline check); `227FH..22AEH`: 16-command dispatch table; `274AH..278FH`: error printer (`Error ...`) |
| `2B88..3C2F` | 4,264 | **Screen editor & shared I/O helpers** | `2BA5H`/`2BDDH` (invoked by `'E'` at `259FH`); `386FH..3990H`: `'ERROR: '`, `'Read which file? '`, `'Write to which file? '`, `'Find? '`, `'PolyPascal-80   Line '` |
| `3C30..6C18` | 12,265 | **Compiler (Lexer, Parser, Codegen)** | `3C30H`: compiler entry (called from `'C'`/`'P'` at `26CEH`); `61C6H` (`emit_inline_bytes`, 78 calls); `6212H` (`emit_byte`); `6916H`/`691CH`/`6923H` (error-check stubs, 134 calls) |
| `6C19..6FFF` | 999 | **Keyword & built-in identifier tables + tail** | `6C19..6F41`: 126 high-bit-terminated (`+0x80` on last char) reserved words and built-ins (`PROGRAM`..`MEM`) |

---

## 2. Monitor Command Dispatch Table (`227FH..22AEH`)

Each entry is 3 bytes: `ASCII_CMD`, `DW handler_addr`.

| Cmd | Handler | Role (verified by strings / calls) |
|---|---|---|
| `H` | `22B6H` | Help (`Help file not found` / `No such help text`) |
| `L` | `235BH` | Load source file (`Loading ...`, `No such file`, `File too big`) |
| `S` | `244DH` | Save source file |
| `N` | `2574H` | New / Name workfile (`Current file is ...`) |
| `D` | `2893H` | Directory listing (`JP CD03` warm/BDOS) |
| `U` | `2933H` | User / status |
| `E` | `259FH` | Edit (calls `2BA5H`, `2BDDH`, `2C3AH`) |
| `C` | `26B5H` | Compile to memory (prints `Compiling`, calls `3C30H` at `26CEH`) |
| `P` | `25E5H` | Program / Compile to `.COM` (`Compiling to ...`) |
| `O` | `25DFH` | Options |
| `F` | `268AH` | Find runtime error |
| `W` | `2597H` | Workfile / toggle |
| `R` | `2873H` | Run (`Running`) |
| `M` | `29CDH` | Memory / Main |
| `Z` | `2A3EH` | Zap |
| `Q` | `2B7EH` | Quit |

---

## 3. Compiler Codegen & Error Primitives

- **`61C6H` (`emit_inline_bytes`, 78 call sites):** Reads inline byte count `B` at return address, emits `B` Z80 instruction bytes via `6212H` (`emit_byte`), and returns past the inline table:
  ```text
  61C6: EX (SP),HL / PUSH BC / LD B,(HL) / INC HL / LD A,(HL) / CALL 6212H / INC HL / DJNZ 61CAH / POP BC / EX (SP),HL / RET
  ```
- **`6916H` / `691CH` / `6923H` (21 / 69 / 44 call sites):** Inline-error expect helpers (`RET NZ` / `RET Z` skipping 1 error-code byte on match; falling through to `LD A,(HL)` error dispatch on mismatch).
- **`6C19H..6F41H` (126 symbols):** Packed uppercase keyword & built-in table (`PROGRAM`, `END`, `FORWARD`, ..., `OVERLA[Y]`, `ZTRUN[C]`, `ZMEMAVAI[L]`, ..., `BDOS`, `BDOSB`, `BIOS`, `BIOSB`, `MEM`).

---

## 4. Recommended Next Steps for `PPAS.COM` Disassembly

1. Load `org/PPAS.COM` in Ghidra at base `0x0100`, apply the 148 RTL symbols (`0100..1F00`) + the 16 monitor command handlers (`227FH..22AEH`) + `3C30H` (`compile_entry`) + `61C6H`/`6212H`/`6916H`/`691CH`/`6923H`.
2. Annotate the `6C19H..6F41H` token/built-in table and trace parser dispatch from `3C30H` downward.

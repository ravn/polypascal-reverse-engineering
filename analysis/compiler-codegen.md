# PolyPascal-80 V3.10 — Compiler og kodegenerering (`MODULE COMPILER`)

Teknisk gennemgang af PolyPascal-80's én-pas compiler i [`disasm/05_COMPILER_DECL.ASM`](../disasm/05_COMPILER_DECL.ASM) .. [`disasm/09_TABLES.ASM`](../disasm/09_TABLES.ASM) (`3C30H..6FFFH`).

## 1. De 5 filer i `MODULE COMPILER`

| Fil | Adresseområde | Ansvar |
|---|---|---|
| [`05_COMPILER_DECL.ASM`](../disasm/05_COMPILER_DECL.ASM) | `3C30H..4A5FH` | `ENTRY`, scopes, `LABEL`/`CONST`/`TYPE`/`VAR`/`PROC`/`FUNC`, forward-pointerløsning |
| [`06_COMPILER_STMT.ASM`](../disasm/06_COMPILER_STMT.ASM) | `4A60H..5527H` | Sætninger (`BEGIN`/`IF`/`WHILE`/`REPEAT`/`FOR`/`CASE`/`WITH`/`GOTO`/`CODE`) + 35 indbyggede procedurer |
| [`07_COMPILER_EXPR.ASM`](../disasm/07_COMPILER_EXPR.ASM) | `5528H..61C5H` | Udtryksgrammatik (`REL_EXPR` -> `ADD_EXPR` -> `MUL_EXPR` -> `FACTOR`), 44 indbyggede funktioner, lvalue load/store |
| [`08_COMPILER_GEN.ASM`](../disasm/08_COMPILER_GEN.ASM) | `61C6H..695CH` | Én-pas Z80-emittere, `.COM`-patchtabel, symboltabel, lexer, `{$...}`-direktiver, fejlhåndtering |
| [`09_TABLES.ASM`](../disasm/09_TABLES.ASM) | `695DH..6FFFH` | Prepopuleret symboltabel (`SYMTAB_BUILTIN_IMG`), 8 indbyggede typedescriptors og keyword/built-in-tabeller |

Alle 5 filer åbner `MODULE COMPILER`, så de deler ét navnerum indadtil og eksponerer kun én indgang udadtil: `COMPILER.ENTRY` (kaldt fra [`RUN_COMPILER`](../disasm/03_MONITOR.ASM#L724) i monitoren).

---

## 2. Symboltabel (vokser nedad fra `SYM_BASE`)

Ved opstart af en oversættelse kopieres [`SYMTAB_BUILTIN_IMG`](../disasm/09_TABLES.ASM#L81) (`695DH..6BC2H`, alle 45 indbyggede typer/konstanter/variabler/filer som `INTEGER`, `MAXINT`, `PI`, `INPUT`, `OUTPUT`, `BUFLEN`, `EHADDR` m.fl.) ind øverst i symboltabellen med `LDDR`:

- Hver post lagres **nedefra og op** (navnet står baglæns med bit 7 sat på det laveste tegn-byte, efterfulgt af `rel_next`-offset og payload), så [`SYM_FIND_COMMON`](../disasm/08_COMPILER_GEN.ASM#L494) kan scanne direkte fra `SYM_SEARCH_TOP` mod `SYM_STOP_PTR`.
- [`SYM_FIND_COMMON`](../disasm/08_COMPILER_GEN.ASM#L494) bruger en 1-indgangs cache (`SYM_CACHE_*`) for at undgå gentagne søgninger på samme identifier.
- Når en blok (`PROCEDURE`/`FUNCTION`) afsluttes i [`COMPILE_BLOCK_BODY`](../disasm/05_COMPILER_DECL.ASM#L1963), rulles lokale symboler tilbage, og alle forward-deklarerede `^Type`-pointere i blokken opløses af [`RESOLVE_PTR_TYPES`](../disasm/05_COMPILER_DECL.ASM#L1883).

---

## 3. Én-pas Z80-kodegenerering og `.COM`-patchtabel

Compileren genererer Z80-maskinkode **direkte i én gennemgang** (ingen AST eller IR):

- `IY` holder den aktuelle output-kodeadresse (PC).
- Hjælperne [`EMIT_BYTE`](../disasm/08_COMPILER_GEN.ASM#L90) og [`EMIT_INLINE_BYTES`](../disasm/08_COMPILER_GEN.ASM#L9) emitterer enten:
  - **Memory-mode (`COMPILE_MODE = 0`):** direkte til RAM ved `(IY)`, med øjeblikkelig backpatching af fremadrettede hop.
  - **`.COM`/`.CHN`-mode (`COMPILE_MODE = 1`):** sekventielt til 128-byte sektorbufferen (`MON_DMA_BUF` -> `OUT_FCB`), hvor fremadrettede 16-bit hopadresser registreres af [`PATCH_WORD`](../disasm/08_COMPILER_GEN.ASM#L196) i en sorteret 4-byte fixup-tabel (`PATCH_TBL_BASE`: `(dw target_addr, dw value)`). Når tabellen fyldes eller oversættelsen slutter, søger [`APPLY_PATCH_TBL`](../disasm/08_COMPILER_GEN.ASM#L272) frem/tilbage i `.COM`-filen og skriver alle 16-bit ord på plads.
  - **Find-mode (`COMPILE_MODE = 2`):** tæller kun `IY` op og stopper med fejl `200` (`Found`), så snart `IY - 1 == REL_ERR_POS`.

---

## 4. Type-descriptorer (`DESC1` / `DESC2`)

Under parsing og udtryksevaluering bruger compileren to 13-byte `STRUCT TYPE_DESC`-registre i arbejds-RAM (`DESC1` og `DESC2` i [`10_WORKRAM.ASM`](../disasm/10_WORKRAM.ASM)):
- Gemmer adresse, adresseringsmåde (`ADDR_MODE`: direkte, indirekte, stak/reg), typekind (`TYPE_KIND`: `03h`=set, `04h`=pointer, `06h`=file, `08h`=string, `09h`=real, `0Ah`=integer/byte, `0Bh`=boolean, `0Ch`=char), grænser og størrelse.
- Indlejrede udtryk og `FOR`/`WITH`-sætninger skubber/popper `DESC1` og `DESC2` direkte på CPU-stakken via `PUSH_DESC1` / `POP_DESC1` (med `EXX`).

---

## 5. Inline compiler-fejl (`COMP_ERR*`)

I stedet for `LD A,code; JP ERROR_ABORT` sparer compileren 2 bytes per fejlkald med 5 makroer (`COMP_ERR`, `COMP_ERR_C`, `COMP_ERR_NC`, `COMP_ERR_Z`, `COMP_ERR_NZ` i [`PPAS_EQU.INC`](../disasm/PPAS_EQU.INC)):
- Hvert kald fylder kun **4 bytes**: `CALL handler` (3 B) + `db error_code` (1 B).
- Hvis betingelsen er falsk, inkrementerer handleren returadressen på stakken med 1 (springer fejlkode-byten over) og returnerer.
- Hvis fejlen udløses, kaldes [`ERROR_ABORT`](../disasm/08_COMPILER_GEN.ASM#L1313), som beregner `ERR_OFFSET` i tekstbufferen og gendanner stakken til `COMP_SAVED_SP`.

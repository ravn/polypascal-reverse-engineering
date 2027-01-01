# PolyPascal-80 V3.10 — Komplet disassemblering

Byte-identisk disassemblering af `org/PPAS.COM` — PolyPascal-80 V3.10 (CP/M Standard Version, 1985, PolyData MicroCenter A/S).

**Mål:** Z80 / CP/M-80 udelukkende. PolyPascal-86 / Piccoline (8086) er eksplicit uden for scope.

## Binæren

| Fil | Størrelse | SHA-256 |
|-----|-----------|---------|
| `org/PPAS.COM` | 28.416 bytes | `5f5962397d663370e59e5670602a31e3626a0cd061dfdcb61f00bceaba1805f4` |

Loadet på `0100H..6FFFH` (konventionel CP/M `.COM`). Entry-point `0100H` → `JP 1F01H` → `JP 20D0H`.

## Disassemblering (`disasm/`)

Filen `disasm/PPAS.ASM` inkluderer modulerne i rækkefølge og verificeres med `./tools/verify_ppas.sh` (`IDENTICAL (28416 bytes)`).

| Fil | Adresser | Linjer | Indhold |
|-----|----------|--------|---------|
| [`01_RUNTIME.ASM`](disasm/01_RUNTIME.ASM) | `0100H..1F00H` | 5548 | Runtime-bibliotek: aritmetik (INTEGER, REAL, SET, STRING), heap, I/O, CP/M BDOS-kald |
| [`02_CONFIG.ASM`](disasm/02_CONFIG.ASM) | `1F01H..20CFH` | 111 | System-entry, editor-tastebindinger og arbejdsfil-strenge (INSTALL-konfiguration) |
| [`03_MONITOR.ASM`](disasm/03_MONITOR.ASM) | `20D0H..2C39H` | 1395 | Interaktiv monitor (L/P/Q/…-kommandoer), FCB-hjælpere, startup |
| [`04_EDITOR.ASM`](disasm/04_EDITOR.ASM) | `2C3AH..3C2FH` | 2578 | Skærmbaseret kildeeditor (gap-buffer, shadow-skærm, 42 kommandoer) |
| [`05_COMPILER_DECL.ASM`](disasm/05_COMPILER_DECL.ASM) | `3C30H..4A5FH` | 2068 | Compiler: entry, scopes, LABEL/CONST/TYPE/VAR/PROC/FUNC, forward-pointeropløsning |
| [`06_COMPILER_STMT.ASM`](disasm/06_COMPILER_STMT.ASM) | `4A60H..5527H` | 1582 | Compiler: sætninger (BEGIN/IF/WHILE/FOR/CASE/WITH/GOTO/CODE) + 35 indbyggede procedurer |
| [`07_COMPILER_EXPR.ASM`](disasm/07_COMPILER_EXPR.ASM) | `5528H..61C5H` | 1996 | Compiler: udtryksgrammatik, 44 indbyggede funktioner, lvalue load/store |
| [`08_COMPILER_GEN.ASM`](disasm/08_COMPILER_GEN.ASM) | `61C6H..695DH` | 1356 | Compiler: Z80-emittere, .COM-patchtabel, symboltabel, lexer, `{$…}`-direktiver, fejlhåndtering |
| [`09_TABLES.ASM`](disasm/09_TABLES.ASM) | `695EH..6FFFH` | 382 | Prepopuleret symboltabel, 8 typedeskriptorer, keyword/built-in-tabeller |
| [`10_WORKRAM.ASM`](disasm/10_WORKRAM.ASM) | `7000H..72C0H` | 215 | Uinitialiseret arbejds-RAM-layout |
| [`PPAS_EQU.INC`](disasm/PPAS_EQU.INC) | — | 260 | Navngivne konstanter og adresse-ekvivalenser |

I alt ca. 17.550 linjer Z80-assembly.

## Verificer

```sh
./tools/verify_ppas.sh
# Forventet: "0 errors, 0 warnings" + "IDENTICAL (28416 bytes)"
```

Kræver `tools/mac/sjasmplus` (lokal arm64-binær, gitignoreret) eller Docker-fallback — se `PROJECT.md` "Starting on a fresh machine" trin 4.

## Arkitektur-noter

- [`analysis/editor-architecture.md`](analysis/editor-architecture.md) — gap-buffer, shadow-skærm, Z80 `EXX`-optimering
- [`analysis/compiler-codegen.md`](analysis/compiler-codegen.md) — én-pas kodegenerering, symboltabel, .COM-patchtabel
- [`analysis/random-generator.md`](analysis/random-generator.md) — runtime tilfældighedsgenerator
- [`analysis/runtime-routines.md`](analysis/runtime-routines.md) — kendte runtime-funktioner med adresser
- [`analysis/ghidra-fidb-guide.md`](analysis/ghidra-fidb-guide.md) — Ghidra Function ID: 221 navngivne funktioner

## Øvrige filer

| Sti | Indhold |
|-----|---------|
| `org/` | Originale binærer (bevares byte-identiske) |
| `samples/source/` | Pascal-kildespesimener |
| `samples/generated/` | Tilsvarende kompilerede `.COM`-filer |
| `analysis/` | Tekniske noter og rapporter |
| `tools/` | Bygge- og analyseværktøjer |
| `PROJECT.md` | Verificerede fakta, gotchas, bootstrap-vejledning |
| `TODO.md` | Åbne opgaver |

# PolyPascal-80 V3.10 — Komplet disassemblering

---

## Tilstand 

Den oprindelige plan var at få Ghidra til at blive rigtigt god til at decompilere programmer oversat med PolyPascal men det viste sig at Ghidra ikke understøtter Pascal.  Planen blev derfor ændret til komplet disassemblering af hele PolyPascal-80 V3.10s binære kode og tilretning af en anden decompiler.

Projektet er 1-1 byte-identisk med distributionen som fundet i Bitarkivet (tak til dem!) og bragt i så god en tilstand med navngivning og kommentarer som jeg har kunnet med AI-hjælp og JetBrains værktøjerne.  Det er et imponerende stykke arbejde der har været lagt i produktet, og det har været en fornøjelse at følge tankegangen hos en dygtig assemblerprogrammør. .

Herefter er min fork af tp3-decompiler projektet blevet beriget med viden om PolyPascal-80 V3.10s kodegenering så det kan decompile byte-identisk alle de binære programmer jeg har kunnet finde.  

Da compileren ikke gemmer debug-information kan man ikke rekonstruere de oprindelige navne på variabler, procedurer og funktioner (her kan AI hjælpe), men alle typer og parametre er korrekt rekonstrueret.  Alle 117 Pascal-kildetekster fra Bitarkivet kan roundtrip-kompileres til byte-identiske binære filer.

Jeg har primært fokuseret på kodegeneringen, og mindre på editoren så der er nok plads til forbedring.

/ravn 2027-01-02

---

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

## Hukommelseslayout — editor

Ved opstart (`STARTUP` i `03_MONITOR.ASM`) inddeles RAM oppefra og ned:

```
CPM_TPA_TOP      ← SP  (1 KB stak)
MEM_TOP          = CPM_TPA_TOP − 1024
SCR_BUF_START    = MEM_TOP − (SCREEN_WIDTH × SCREEN_HEIGHT)   ; shadow-skærmbuffer
TEXT_MAX         = SCR_BUF_START − SCREEN_WIDTH               ; 1-linjes FLUSH_ROW-arbejdsbuffer
                   ↑ fri editorbuffer ↑
TEXT_HIGH_END    ← sentinel (0Dh) øverst i øvre tekstblok
TEXT_HIGH_START  ← start på tekst *efter* markøren  (øvre gap-kant)
  [    GAP    ]  ← fri plads (markørens position i bufferen)
TEXT_LOW_END     ← slut på tekst *før* markøren     (nedre gap-kant)
TEXT_LOW_START   ← start på kildeteksten
ERM_BUF          ← danske fejlmeddelelser (PPAS.ERM)
0100H            ← PPAS.COM kode
```

Editoren er en **gap-buffer**: tekst før markøren ligger sammenhængende i `[TEXT_LOW_START..TEXT_LOW_END)`, tekst efter i `[TEXT_HIGH_START..TEXT_HIGH_END)`. Indsættelse og sletning ved markøren er O(1); markørflytning er O(n) bytes med `EXX`-registerbankskift.

Skærm­opdatering er inkrementel: `FLUSH_ROW` sammenligner én linje mod `SCR_BUF_START`-shadow­bufferen og sender kun de ændrede bytes til terminalen.

## Hukommelseslayout — compiler

Under oversættelse (`COMPILER.ENTRY` i `05_COMPILER_DECL.ASM`) deler compileren RAM med editoren via et overlay-område (`71F5H..7218H`):

```
CPM_TPA_TOP
  ↑ DATA_TOP      ← statisk dataallokeringspeger (vokser nedad)
  ↑   [brugerdata: globale variabler, strings, …]
  ↑ SYM_BASE
  ↑   [symboltabel — vokser nedad fra SYM_BASE]
  ↑     SYMTAB_BUILTIN_IMG (kopieres ind ved start: 45 indbyggede symboler)
  ↑ SYM_STOP_PTR  ← bundgrænse for symboltabellen
  
  IY              ← aktuel kode-PC (output-markør, vokser opad)
  [genereret Z80-kode]
  CODE_START      ← kodestart (TEXT_LOW_END+1 eller 1F01H)

7000H..72C0H    ← WORKRAM (delt monitor/editor/compiler-variable)
  COMPILE_MODE   (0=RAM, 1=.COM-fil, 2=Find-fejl, FFh=kompileret-i-RAM)
  PATCH_TBL_BASE ← .COM-mode fixup-tabel: sorterede (target_addr, value)-par
  DESC1 / DESC2  ← 13-byte type-deskriptorer under udtryksanalyse
```

Compileren genererer Z80-maskinkode **direkte i én gennemgang** (ingen AST eller IR). I `.COM`-mode skriver fremadrettede hop-adresser til en fixup-tabel (`PATCH_TBL_BASE`) og retter dem på plads i filen via `APPLY_PATCH_TBL`.

## ABI — kalde-konvention (DOCUMENTED)

Parametre passes på Z80-stakken; **callee popper** egne parametre ved entry (returadresse ligger øverst). Lokale variable er **statisk allokerede** på faste adresser for hele kørslen — ingen stak-frames.

| Type | Parameter (push) | Retur |
|------|-----------------|-------|
| Scalar (INTEGER, BYTE, BOOLEAN, CHAR) | 16-bit word (H=0 hvis byte) | `HL` (H=0) |
| REAL | 3 × 16-bit word (`L`=exp, `H..B`=mantissa) | `BC`, `DE`, `HL` |
| STRING | length-byte + chars på stakken | øverst på stakken |
| SET | altid 32 bytes på stakken | — |
| VAR-parameter | 16-bit adresse | — |
| Array/Record | 16-bit adresse (intet pushet) | — |

Registerkonvention: skalære operationer bruger `AF BC DE HL`; andre også `IX IY`; REAL-operationer tillige alternativ registerbank (`EXX`). Se [`analysis/abi.md`](analysis/abi.md).

## Overlay-mekanisme

`OVERLAY PROCEDURE` / `OVERLAY FUNCTION` kompileres til separate filer `PROG.000`, `PROG.001`, … (op til 100). Compileren skriver en **16-byte stub** i `.COM`-filen:

```
stub+00h (3 B)  CALL OVERLAY_LOAD
stub+03h (2 B)  dw FFFFh          ; cached sektor (FFFFh = ikke indlæst)
stub+05h (11 B) "PROGNAME000"     ; CP/M 8.3 filnavn uden punktum
stub+10h (N×128 B) ds …           ; overlay-kodeområde i RAM (00h-fyldt i .COM)
```

`OVERLAY_LOAD` i runtime sammenligner `cached_rec` mod hvad der aktuelt ligger i RAM og springer diskindlæsning over ved cache-hit. Overlays kan kun bruges i `.COM`-mode (fejl 96 ved RAM-kompilering). Se [`analysis/overlay-mechanism.md`](analysis/overlay-mechanism.md).

## tp3-decompiler

Python-decompiler i `tp3-decompiler/` der rekonstruerer Pascal-kildetekst fra `.COM`-filer og round-tripper dem (dekompilér → rekompilér → sammenlign):

```sh
# Dekompilér én fil (auto-detekterer TP 1.00–3.01 og ppas310):
python3 tp3-decompiler/tpdecomp/main.py samples/generated/HEXDEC.COM [OUT.PAS]

# Round-trip (dekompilér → rekompilér → sammenlign):
python3 tp3-decompiler/tools/rt2.py samples/generated/HEXDEC.COM

# Batch-regressionstest (alle TP-versioner + alle PolyPascal-80-mål):
python3 tp3-decompiler/tools/test_all.py
```

Status: 117/117 `.PAS`-filer fra BitArchive-korpus rekompilerer rent; 14/14 rigtige CP/M-80 `.COM`-binærer dekompilerer med 0 `inline()`.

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

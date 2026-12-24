# Built-in identifier coverage

Universe: the standard identifiers listed in manual SW1402 (3.11),
Chapter 1, pp. 12-13 -- the "common to all versions" list (104 names)
plus the "PolyPascal-80 only" list (15 names) = 119 unique names.
VERIFIED by careful OCR re-read of the identifier lists and of the
defining chapters (8.4, 8.6, 9.3, 17, 21, 22, 24). The binary under
test is V3.10, one minor version behind the manual; where the two
disagree, the compiler's behaviour is reported as VERIFIED-BINARY.

Excluded, with reasons:

- `fmt`, `seg`, `ofs`, `aiofs`, ... -- MS-DOS -86 and CP/M -86 lists
  only (Chapter 1). Not PolyPascal-80.
- Reserved words (BEGIN, PROGRAM, ...) -- compiler keywords, not
  predefined identifiers.

Evidence: `samples/source/*.PAS` compiled with `tools/ppas` only.
A "specimen" means a program in `samples/source/` that references the
identifier and compiled cleanly (the `work/*.compile.log` files are
gitignored; the specimens themselves are the evidence). All 119 names
now have at least one specimen, except the two cases below.

## Findings

- **Blink strings are `blkon` / `blkoff`, not `bikon` / `bikoff`.**
  The Chapter 8.6 body prints `bikon` / `bikoff`; the Chapter 1 list
  prints `bklon` / `bikoff`; the manual's own index prints `blkon`
  (p. 49). V3.10 accepts `blkon` and `blkoff` (specimen `BIUBLK`)
  and rejects `bikon` (Error 45, "unknown identifier"). The `i` is
  an `l` misprint/misread in the 3.11 text; the compiler is the
  ground truth. The other terminal strings (`clrhom` ... `alloff`)
  compile as printed -- `rvson`, `rvsoff`, `alloff` verified in
  `BIUBIK3` during the audit (specimen removed: `INSTCRT` covers
  them).
- **`ovclose` is a phantom identifier.** It appears only in the
  Chapter 1 list; no definition exists anywhere in the manual OCR,
  and V3.10 rejects a bare `ovclose;` call with Error 60
  ("unknown identifier", specimen `BIUOVC` -- kept as negative
  evidence, intentionally not compiling). Overlay files are opened
  and closed automatically (manual p. 1; Chapter 15.9).
- **`concat` is a real multi-argument function** (Chapter 8.4,
  "udelukkende medtaget for kompatibilitet" -- `+` does the same).
  `BIUCONC` uses the function form; `STRBUILT` uses `+`.
- **`seof` / `seoln`** (Chapter 17): text-file functions that skip
  and test for end-of-file / end-of-line, ignoring blanks, TABs and
  CR/LF. Specimen `BIUSEOF`.
- **`execute` vs `chain`** (Chapter 19): `execute(f)` starts a
  standalone `.COM` program; `chain(f)` activates a `.OBV` object
  file that needs the runtime already resident. Specimen `BIUEXE`
  (`{$I-}` / `{$I+}` form, as in the manual).
- **Driver address variables** (Chapter 22): `csaddr`, `ciaddr`,
  `coaddr`, `loaddr`, `aoaddr`, `aiaddr`, `uoaddr`, `uiaddr` are
  predefined variables holding the addresses of the const / conin /
  conout / lstout / auxout / auxin / usrout / usrin drivers.
  Reading them compiles (`BIUADDR`); assigning `loaddr := addr(...)`
  is the documented custom-driver activation pattern.
- **Pointer variables** (Chapter 24): `hptr` (heap pointer),
  `rptr` (procedure-stack pointer), `sptr` (CPU-stack pointer) are
  typeless predefined variables. Specimen `BIUHP` reads them via
  `ord(...)`.
- **`mem` / `port`** (Chapter 9.3): predefined arrays for direct
  memory / I/O-port access. Specimen `BIUPORT` writes `port[$46]`.
- **Predefined files** `aux` / `usr` (AUX: / USR: devices): specimens
  `BIUAUX`, `BIUUSR`.
- **System calls**: `bdos` (procedure + function) in `BDOSIO`;
  `bdosb` (byte form) and `bios` (procedure form) added in
  `BIUBDOS` / `BIUBIOS` (`biosb` already in `BIOSIO`).

## Full table

| identifier | specimen(s) |
|---|---|

| `abs` | `SCALAR`, `CALCU`, `MATHFN`, `CALC`, `CALCDEC` |
| `addr` | `INSTALLU`, `DBSBDY`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `PTR2` |
| `aiaddr` | `BIUADDR` |
| `allocate` | `CROSSREF`, `CRDEC`, `CROSSU`, `ALLOC` |
| `alloff` | `INSTCRT` |
| `aoaddr` | `BIUADDR` |
| `arctan` | `CALCU`, `MATHFN`, `CALC`, `CALCDEC` |
| `assign` | `FIO`, `FLUSH1`, `FIOW`, `TYPEDF`, `BIUEXE`, `CROSSREF`, `TXTSEEK`, `IORES2`, `FLGI`, `INSTALLU`, `IORES`, `FILEOPS`, `CRDEC`, `CROSSU`, `EOFTEST`, `BLKWRT`, `DBSBDY`, `EOFDBG`, `DBSBODY`, `HEXDUMP`, `UIDIR`, `DBS`, `INSTALL`, `DBL9`, `EOLN1`, `HEXDUMPU`, `UNTSEEK`, `REN1` |
| `aux` | `BIUAUX` |
| `bdos` | `BIUBDOS`, `BDOSIO`, `INSTALLU`, `INSTALL` |
| `bdosb` | `BIUBDOS` |
| `bikoff` | `BIUBLK (as blkoff)` |
| `bios` | `BIUBIOS` |
| `biosb` | `BIOSIO` |
| `bklon` | `BIUBLK (as blkon)` |
| `blockread` | `INSTALLU`, `BLKWRT`, `HEXDUMP`, `INSTALL`, `HEXDUMPU`, `UNTSEEK` |
| `blockwrite` | `INSTALLU`, `BLKWRT`, `INSTALL`, `UNTSEEK` |
| `boolean` | `BOOLLOG`, `SCALAR`, `CROSSREF`, `CALCU`, `INSTALLU`, `PROGRAM`, `CRDEC`, `CROSSU`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `BYTECHAR`, `PRDEC`, `CALC`, `PRIMES`, `CALCDEC` |
| `buflen` | `BUFLEN`, `CALCU`, `INSTALLU`, `INSTALL`, `CALC` |
| `byte` | `READBYT`, `INSTCRT`, `INSTALLU`, `BLKWRT`, `DBSBDY`, `DBSBODY`, `HEXDUMP`, `DBS`, `INSTALL`, `DBL9`, `BYTECHAR`, `HEXDUMPU`, `CALCDEC`, `UNTSEEK` |
| `chain` | `CROSSREF`, `CROSSU` |
| `char` | `CHR2`, `SCALAR`, `CROSSREF`, `READBYT`, `CALCU`, `INSTCRT`, `INSTALLU`, `CRDEC`, `CROSSU`, `UZ`, `DBSBDY`, `DBL10`, `CHARCMP`, `DBSBODY`, `BIUSEOF`, `HEXDUMP`, `DBS`, `INSTALL`, `DBL9`, `CHARCAT`, `BYTECHAR`, `HEXDUMPU`, `CALC`, `CALCDEC`, `DATABASE`, `RECV` |
| `chr` | `CHR2`, `CROSSREF`, `CALCU`, `INSTCRT`, `INSTALLU`, `CRDEC`, `CROSSU`, `DBSBDY`, `DBL10`, `CHARCMP`, `DBSBODY`, `HEXDUMP`, `DBS`, `INSTALL`, `DBL9`, `HEXDUMPU`, `CALC`, `CALCDEC`, `DATABASE` |
| `ciaddr` | `BIUADDR` |
| `close` | `FIO`, `FLUSH1`, `FIOW`, `TYPEDF`, `CROSSREF`, `TXTSEEK`, `FLGI`, `INSTALLU`, `IORES`, `FILEOPS`, `CRDEC`, `CROSSU`, `EOFTEST`, `BLKWRT`, `DBSBDY`, `EOFDBG`, `DBSBODY`, `HEXDUMP`, `DBS`, `INSTALL`, `DBL9`, `EOLN1`, `HEXDUMPU`, `UNTSEEK`, `REN1` |
| `clreol` | `INSTCRT`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `DBL9`, `DATABASE` |
| `clreos` | `INSTCRT` |
| `clrhom` | `INSTCRT`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `DBL9`, `DATABASE` |
| `coaddr` | `BIUADDR` |
| `con` | `INSTALLU`, `HEXDUMP`, `INSTALL`, `HEXDUMPU` |
| `concat` | `BIUCONC` |
| `copy` | `CALCU`, `INSTCRT`, `INSTALLU`, `STRBUILT`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `CALC`, `CALCDEC`, `DATABASE` |
| `cos` | `CALCU`, `CALC`, `CALCDEC`, `REALIO` |
| `csaddr` | `BIUADDR` |
| `delete` | `INSTCRT`, `STRBUILT`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `DBL9`, `DATABASE` |
| `dellin` | `INSTCRT` |
| `eof` | `TYPEDF`, `CROSSREF`, `CRDEC`, `CROSSU`, `EOFTEST`, `EOFDBG` |
| `eoln` | `EOLN1` |
| `erase` | `FILEOPS` |
| `execute` | `BIUEXE` |
| `exit` | `CROSSREF`, `INSTCRT`, `INSTALLU`, `CROSSU`, `EXITT`, `INSTALL` |
| `exp` | `CALCU`, `CALC`, `CALCDEC`, `REALIO` |
| `false` | `BOOLLOG`, `SCALAR`, `CROSSREF`, `CALCU`, `INSTCRT`, `INSTALLU`, `PROGRAM`, `CRDEC`, `CROSSU`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `PRDEC`, `CALC`, `NK3`, `PRIMES`, `CALCDEC`, `DATABASE`, `NK4`, `NK5`, `NK7`, `NK6` |
| `fill` | `INSTCRT`, `FILLT`, `INSTALLU`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `DATABASE` |
| `flush` | `FLUSH1` |
| `frac` | `MATHFN` |
| `gotoxy` | `CRT1`, `INSTCRT`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `DBL9`, `DATABASE` |
| `halt` | `INSTALLU`, `DBSBDY`, `DBSBODY`, `HEXDUMP`, `DBS`, `INSTALL`, `DBL9`, `HALT1`, `HEXDUMPU` |
| `hi` | `SCALAR`, `QSORT`, `QSORTU`, `PROC0`, `QSDEC` |
| `hptr` | `BIUHP` |
| `input` | `CROSSREF`, `CALCU`, `INSTALLU`, `CRDEC`, `CROSSU`, `DBL10`, `BIUSEOF`, `HEXDUMP`, `INSTALL`, `DBL9`, `HEXDUMPU`, `CALC`, `DATABASE` |
| `insert` | `INSTALLU`, `STRBUILT`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `DATABASE` |
| `inslin` | `INSTCRT` |
| `int` | `CALCU`, `MATHFN`, `CALC`, `CALCDEC` |
| `integer` | `VALREAL`, `UNARY`, `FLGBM`, `FLGU2`, `FIO`, `UIF`, `FLUSH1`, `TYPEDF`, `SCALAR`, `PROCP`, `BIUEXE`, `ATTST`, `QSORT`, `CROSSREF`, `LOCAL`, `BIUBDOS`, `BDOSIO`, `TXTSEEK`, `QSORTU`, `D2`, `FLGU4`, `EXT`, `CALCU`, `UFN`, `INSTCRT`, `LOCALA`, `REC`, `FUNC`, `ARRC`, `ARCRM`, `INSTALLU`, `PROGRAM`, `MATHFN`, `ARR2M`, `BITLOGIC`, `WHILE`, `ARR`, `S3DM`, `FILEOPS`, `COMPARE`, `STRBUILT`, `ARR2`, `ARRR`, `CRDEC`, `CROSSU`, `QSDEC`, `BLKWRT`, `DBSBDY`, `UREC`, `DBL10`, `UCSE`, `FOR`, `CHARCMP`, `SUBDIV`, `VARARR`, `DBSBODY`, `BITS`, `HEXDUMP`, `CASE`, `UARR`, `DBS`, `INSTALL`, `S3DP`, `DBL9`, `ARRSM`, `PTR2`, `D2DEC`, `PRDEC`, `HEXDUMPU`, `NK2`, `CALC`, `NK3`, `UTEST`, `PRIMES`, `MISC1`, `CALCDEC`, `NK1`, `ALLOC`, `OVL`, `DATABASE`, `FLGB`, `NK4`, `NK5`, `ARITH`, `PTR`, `UNTSEEK`, `RECV`, `TW9`, `BIOSIO`, `UHEAP`, `NK7`, `NK6`, `WITH`, `FLGW`, `UEXIT` |
| `intoff` | `INSTCRT` |
| `inton` | `INSTCRT` |
| `iores` | `BIUEXE`, `CROSSREF`, `IORES2`, `INSTALLU`, `IORES`, `CRDEC`, `CROSSU`, `DBSBDY`, `DBSBODY`, `HEXDUMP`, `DBS`, `INSTALL`, `DBL9`, `HEXDUMPU` |
| `kbd` | `INSTCRT`, `INSTALLU`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `DATABASE` |
| `keypress` | `CRT1`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `DBL9`, `DATABASE` |
| `len` | `CROSSREF`, `BIUCONC`, `CALCU`, `INSTCRT`, `INSTALLU`, `STRBUILT`, `CRDEC`, `CROSSU`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `CALC`, `CALCDEC`, `DATABASE` |
| `length` | `CROSSREF`, `INSTCRT`, `FILEOPS`, `CROSSU`, `DBL10`, `DBL9`, `DATABASE` |
| `ln` | `CALCU`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `DBL9`, `CALC`, `CALCDEC`, `DATABASE`, `REALIO` |
| `lo` | `SCALAR`, `QSORT`, `QSORTU`, `QSDEC` |
| `loaddr` | `BIUADDR` |
| `lst` | `CROSSREF`, `CRDEC`, `CROSSU`, `DBSBDY`, `DBL10`, `DBSBODY`, `HEXDUMP`, `DBS`, `DBL9`, `HEXDUMPU`, `DATABASE` |
| `mark` | `ALLOC`, `PTR` |
| `maxint` | `DBSBDY`, `DBSBODY`, `DBS`, `DBL9` |
| `mem` | `INSTALLU`, `INSTALL` |
| `memavail` | `UIF`, `CROSSREF`, `CRDEC`, `CROSSU` |
| `move` | `INSTCRT`, `INSTALLU`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `MISC1`, `DATABASE` |
| `new` | `CROSSREF`, `INSTALLU`, `CRDEC`, `CROSSU`, `DBSBDY`, `UREC`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `DATABASE`, `PTR`, `UHEAP` |
| `odd` | `PROGRAM`, `BITS`, `PRIMES` |
| `ord` | `CHR2`, `CROSSREF`, `BIUHP`, `CALCU`, `INSTCRT`, `INSTALLU`, `CRDEC`, `CROSSU`, `DBSBDY`, `BIUBIOS`, `DBL10`, `CHARCMP`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `PTR2`, `CALC`, `CALCDEC`, `DATABASE` |
| `output` | `QSORT`, `CROSSREF`, `QSORTU`, `INSTALLU`, `CRDEC`, `CROSSU`, `DBSBDY`, `DBL10`, `DBSBODY`, `HEXDUMP`, `DBS`, `INSTALL`, `DBL9`, `HEXDUMPU`, `DATABASE` |
| `ovclose` | `BIUOVC` |
| `ovdrive` | `OVD1` |
| `pi` | `CALCU`, `INSTALLU`, `INSTALL`, `CALC`, `CALCDEC` |
| `port` | `BIUPORT` |
| `position` | `CROSSREF`, `INSTCRT`, `CROSSU` |
| `pred` | `SCALAR`, `INSTALLU`, `INSTALL` |
| `ptr` | `INSTALLU`, `DBSBDY`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `PTR2` |
| `pwrten` | `MISC1` |
| `random` | `QSORT`, `QSORTU`, `QSDEC`, `MISC1` |
| `randomize` | `MISC1` |
| `read` | `FLGBM`, `TYPEDF`, `CROSSREF`, `READBYT`, `BUFLEN`, `CALCU`, `INSTCRT`, `INSTALLU`, `FILEOPS`, `CRDEC`, `CROSSU`, `DBSBDY`, `DBL10`, `DBSBODY`, `BIUSEOF`, `DBS`, `INSTALL`, `DBL9`, `CALC`, `CALCDEC`, `DATABASE`, `FLGB` |
| `readln` | `FIO`, `CROSSREF`, `TXTSEEK`, `INSTALLU`, `IORES`, `CRDEC`, `CROSSU`, `EOFTEST`, `EOFDBG`, `HEXDUMP`, `INSTALL`, `EOLN1`, `HEXDUMPU`, `REALIO`, `READSTD` |
| `real` | `VALREAL`, `UNARY`, `REALINT`, `REALCMP`, `CROSSREF`, `CALCU`, `MATHFN`, `STRBUILT`, `CRDEC`, `CROSSU`, `STRCONV`, `REAL`, `CALC`, `MISC1`, `CALCDEC`, `REALIO` |
| `release` | `ALLOC`, `PTR` |
| `rename` | `REN1` |
| `reset` | `FIO`, `TYPEDF`, `CROSSREF`, `TXTSEEK`, `IORES2`, `INSTALLU`, `IORES`, `FILEOPS`, `CRDEC`, `CROSSU`, `EOFTEST`, `BLKWRT`, `DBSBDY`, `EOFDBG`, `DBSBODY`, `HEXDUMP`, `UIDIR`, `DBS`, `INSTALL`, `DBL9`, `EOLN1`, `HEXDUMPU`, `UNTSEEK`, `REN1` |
| `rewrite` | `FLUSH1`, `FIOW`, `TYPEDF`, `CROSSREF`, `TXTSEEK`, `FLGI`, `FILEOPS`, `CRDEC`, `CROSSU`, `BLKWRT`, `DBSBDY`, `DBSBODY`, `HEXDUMP`, `DBS`, `DBL9`, `HEXDUMPU`, `UNTSEEK` |
| `round` | `MATHFN` |
| `rptr` | `BIUHP` |
| `rvsoff` | `INSTCRT` |
| `rvson` | `INSTCRT` |
| `seek` | `TXTSEEK`, `INSTALLU`, `FILEOPS`, `DBSBDY`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `UNTSEEK` |
| `seof` | `BIUSEOF` |
| `seoln` | `BIUSEOF` |
| `sin` | `CALCU`, `CALC`, `CALCDEC`, `REALIO` |
| `size` | `INSTALLU`, `DBSBDY`, `DBL10`, `DBSBODY`, `DBS`, `INSTALL`, `DBL9`, `MISC1`, `DATABASE` |
| `sptr` | `BIUHP` |
| `sqr` | `SCALAR`, `REALIO` |
| `sqrt` | `CALCU`, `MATHFN`, `CALC`, `CALCDEC` |
| `str` | `STRINT`, `CALCU`, `INSTCRT`, `STRCONV`, `CALC` |
| `succ` | `SCALAR`, `INSTALLU`, `INSTALL` |
| `swap` | `SCALAR`, `VARARR` |
| `text` | `FIO`, `FIOW`, `CROSSREF`, `TXTSEEK`, `IORES2`, `FLGI`, `INSTALLU`, `IORES`, `CRDEC`, `CROSSU`, `EOFTEST`, `EOFDBG`, `HEXDUMP`, `UIDIR`, `DBS`, `INSTALL`, `EOLN1`, `HEXDUMPU`, `REN1` |
| `trm` | `INSTALLU`, `INSTALL` |
| `true` | `BOOLLOG`, `SCALAR`, `CROSSREF`, `UEXIT2`, `CALCU`, `INSTCRT`, `INSTALLU`, `PROGRAM`, `CRDEC`, `CROSSU`, `DBSBDY`, `DBL10`, `DBSBODY`, `BITS`, `DBS`, `INSTALL`, `DBL9`, `BYTECHAR`, `PRDEC`, `CALC`, `NK3`, `PRIMES`, `CALCDEC`, `NK4`, `NK5`, `NK7`, `NK6` |
| `trunc` | `MATHFN` |
| `uiaddr` | `BIUADDR` |
| `ulnoff` | `INSTCRT` |
| `ulnon` | `INSTCRT` |
| `uoaddr` | `BIUADDR` |
| `usr` | `BIUUSR` |
| `val` | `VALREAL`, `CALCU`, `INSTCRT`, `INSTALLU`, `STRBUILT`, `INSTALL`, `CALC`, `CALCDEC` |
| `write` | `FLUSH1`, `TYPEDF`, `QSORT`, `CROSSREF`, `QSORTU`, `CALCU`, `INSTCRT`, `INSTALLU`, `PROGRAM`, `FILEOPS`, `CRDEC`, `CROSSU`, `QSDEC`, `DBSBDY`, `DBL10`, `BIUBLK`, `DBSBODY`, `HEXDUMP`, `DBS`, `INSTALL`, `DBL9`, `PRDEC`, `HEXDUMPU`, `CALC`, `PRIMES`, `CALCDEC`, `DATABASE`, `BIUAUX` |
| `writeln` | `TW5`, `ATTLIB`, `FLGU3`, `CHR2`, `VALREAL`, `UNARY`, `REALINT`, `FLGBM`, `ATTINC`, `FLGU2`, `TW4`, `STRCMP`, `TW6`, `FIO`, `CRT1`, `BOOLLOG`, `SET`, `UIF`, `FLUSH1`, `SEQ4`, `ATTMAIN`, `REALCMP`, `FIOW`, `STRINT`, `TYPEDF`, `MIXED`, `SCALAR`, `TW7`, `TW3`, `PROCP`, `BIUEXE`, `ATTST`, `QSORT`, `CROSSREF`, `LOCAL`, `READBYT`, `UEXIT2`, `BIUBDOS`, `BDOSIO`, `UPCASE`, `TXTSEEK`, `IORES2`, `QSORTU`, `ZMID`, `BIUCONC`, `FLGU4`, `PROC0`, `BUFLEN`, `BIUHP`, `EXT`, `CALCU`, `UFN`, `FLGI`, `INSTCRT`, `TW1`, `LOCALA`, `REC`, `LIBP`, `FUNC`, `FILLT`, `ARRC`, `LIBQ`, `FLAGD`, `ARCRM`, `INSTALLU`, `ATTINC2`, `FLAGF`, `ZINC`, `STREQ`, `IORES`, `BIUPORT`, `PROGRAM`, `MATHFN`, `LIBR`, `ARR2M`, `FLAGP`, `FLAGG`, `BITLOGIC`, `WHILE`, `ARR`, `S3DM`, `FILEOPS`, `FLAGC`, `COMPARE`, `STRBUILT`, `ARR2`, `ARRR`, `CRDEC`, `CROSSU`, `QSDEC`, `EOFTEST`, `BLKWRT`, `MINIMAL`, `LIBC`, `UZ`, `DBSBDY`, `OVD1`, `UREC`, `DBL10`, `UCSE`, `EOFDBG`, `FLAGZ`, `STRCONV`, `FOR`, `CHARCMP`, `SUBDIV`, `VARARR`, `DBSBODY`, `BITS`, `NPF_T`, `BIUSEOF`, `STR`, `HEXDUMP`, `EXITT`, `CASE`, `TW10`, `UARR`, `UIDIR`, `FLAGK`, `DBS`, `INSTALL`, `S3DP`, `DBL9`, `ARRSM`, `HALT1`, `TW12`, `EOLN1`, `PTR2`, `CHARCAT`, `BYTECHAR`, `REAL`, `PRDEC`, `HEXDUMPU`, `NK2`, `CALC`, `NK3`, `UTEST`, `PRIMES`, `MISC1`, `FLGCU`, `TWOINC`, `CALCDEC`, `NK1`, `FLG0`, `ALLOC`, `OVL`, `DATABASE`, `BIUAUX`, `NPF2`, `FLGU`, `FLGB`, `NK4`, `NK5`, `ARITH`, `FLGC`, `PTR`, `REALIO`, `FLGVP`, `UNTSEEK`, `READSTD`, `RECV`, `TW9`, `UNEST`, `DATMAN_T`, `FLGC2`, `SETOPS`, `FLGV`, `BIUADDR`, `BIOSIO`, `UHEAP`, `NK7`, `NK6`, `WITH`, `FLAG86`, `REN1`, `TW8`, `UEXIT` |

## Predefined strings map 1:1 to config-head sequence slots (VERIFIED-BINARY)

Owner hypothesis, confirmed by disassembly of `BIUTRM` and `BIUBLK`
(generated code, `tools/ppas` output): each predefined string
identifier compiles to `LD HL, <config-head slot>` followed by
`CALL 00579h` (write length-prefixed string at HL to the console).
The identifiers are aliases for the 9-byte sequence fields in the
INSTALL config record (`analysis/installer-doc.md` layout), not
string literals baked into the program.

| identifier | config slot | identifier | config slot |
|---|---|---|---|
| `clrhom` | 0x0158 | `rvson` | 0x0185 |
| `clreos` | 0x0161 | `rvsoff` | 0x018E |
| `clreol` | 0x016A | `inton` | 0x0197 |
| `inslin` | 0x0173 | `intoff` | 0x01A0 |
| `dellin` | 0x017C | `ulnon` | 0x01A9 |
| | | `ulnoff` | 0x01B2 |
| | | `blkon` | 0x01BB |
| | | `blkoff` | 0x01C4 |
| | | `alloff` | 0x01CD |

Evidence: `BIUTRM` emits, in source order, `LD HL,00158h`,
`LD HL,00185h`, `LD HL,0018Eh`, `LD HL,001CDh`, `LD HL,001A9h`;
`BIUBLK` emits `LD HL,001BBh` / `LD HL,001C4h`. Consequence: the
string identifiers have no independent storage -- INSTALL (or a
hand patch of the config head) fully determines their values, and
an unconfigured copy (zero-length sequences) prints nothing for
them. `gotoxy` is the one sequence-driven built-in that is not a
plain string alias; it uses the GOTOXY lead-in/separator/
terminator fields at 0x0142-0x0157.

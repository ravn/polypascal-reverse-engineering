# Runtime routines — living catalogue

**Coverage status (2026-12-24, corrected): substantially catalogued,
not finished.** 138 routines named in the table below (139 in the
`runtime-routines.json` mirror via `tools/export_catalogue.py`),
covering `0x0325`–`0x1A9F` with register conventions from generated
`.COM` specimens; boundaries by adjacency attribution (next routine
start). Remaining gaps: head `0x264`–`0x324` (193 B, uncharacterised),
per-output patching in `0x1E0E`–`0x1F00` (VERIFIED 2026-12-25:
not uninitialized memory — two `PROGRAM` builds are byte-identical
including this region; `ARITH` differs with program-specific
immediates (`ld de,0FC72h; call 00515h` at 0x1F0E), i.e. patched
code copied from the compiler's memory), and `runtime-map.md`'s
routine table (still empty — presentation only). A prior header in
this file claimed "~10 characterised"; that was wrong — it was
measured from this file's opening rows only and contradicted the
138-row table and JSON. (An earlier draft of this note also said
"call-graph pass NOT queued" — still true; owner decision pending.)

Goal (owner): progressively describe and name runtime routines as
evidence appears. This is **not** a full reverse engineering at
this stage. Every entry below is VERIFIED-BINARY from generated
`.COM` files compiled by `org/PPAS.COM` (V3.10) under cpmemu,
unless labelled otherwise.

Runtime prefix: `0x0100-0x1E0D` (7,694 bytes, file offsets
`0x0000-0x1E0D`), byte-identical across generated programs;
user code starts at `0x1F01` (EOFR). Bytes `0x1E0E-0x1F00`
differ per program (patched data/code, e.g. the exit routine
below). The compiler writes the whole runtime to disk from its
own memory (owner: the linker is very simple — the compiler
knows where everything lies and generates simple code fast);
an empty program is exactly runtime + a 29-byte exit stub.

## Entry / exit (disassembled from `work/empty.com`, 29 bytes)

```asm
1F01  LD SP,0100h
      LD HL,0FC80h ; LD BC,0FF00h ; CALL 0325h   ; runtime init
      LD HL,1F1Eh  ; LD DE,0FC78h ; LD BC,0FD00h ; LD A,1
      CALL 0515h
      JP  1EEBh    ; exit
```

## Call targets seen so far (unnamed)

| Address | Called from | Context |
|---|---|---|
| `0325h` | entry stub | init; HL=`0FC80h`, BC=`0FF00h` |
| `0515h` | entry stub | init; HL=code end, DE=data start, BC=`0FD00h`, A=1 |
| `1EEBh` | entry stub (JP) | exit |
| `014DCh` | `ARITH`/`BYTECHAR` | writeln prologue (all scalar types) |
| `01756h` | `ARITH` after `PUSH HL; LD HL,0` | write integer |
| `01752h` | `BYTECHAR` `writeln(c)` | write char |
| `017BBh` | `BYTECHAR` `writeln(f)` | write boolean |
| `017FDh` | all scalar `writeln` | shared suffix, before `01E2Ah` |
| `01E2Ah` | all scalar `writeln` | shared suffix (newline?) |
| `00695h` | `BYTECHAR` assignments | range check; value in HL, bound in BC |
| `006BEh` | `COMPARE` `=` | boolean in bit 0 of L |
| `0070Bh` | `COMPARE` `>` | boolean in bit 0 of L |
| `0071Fh` | `COMPARE` `<` | boolean in bit 0 of L |
| `006D1h` | `COMPARE` `<>` | boolean in bit 0 of L |
| `006F7h` | `COMPARE` `<=` | boolean in bit 0 of L |
| `006E4h` | `COMPARE` `>=` | boolean in bit 0 of L |
| `006A5h` | `FOR` setup (`to`) | HL := start, DE := end - start |
| `006B5h` | `FOR` setup (`downto`) | HL := start, DE := start - end |
| `0068Bh` | array index range check | index in HL, upper bound in DE |
| `00547h` | procedure entry (`{$A-}`) | save work area; BC=size, HL=data start |
| `00561h` | procedure exit (`{$A-}`) | restore work area + return; BC=size, DE=data start |
| `00579h` | string assignment / `FIO` readln | set current string from HL |
| `0058Ch` | string literal setup | literal (length+chars) follows in code |
| `00621h` | string assignment | copy literal into variable; B=max length |
| `017DAh` | `writeln(s)` | write string variable |
| `017EAh` | `writeln('lit')` | print embedded literal |
| `006CCh` | `STREQ`/`STRCMP` `=` | `string_eq` — result in bit 0 of L |
| `00775h` | `QSORT` `random(30000)` | `random` — seed/arg in HL, result in DE |
| `013B0h` | `FIOW` `assign(f, name)` | assign with embedded name literal |
| `013B1h` | `TYPEDF`/`HEXDUMP` `assign` | `assign` using current string (HL pushed, embedded name) |
| `01840h` | `TYPEDF` `rewrite(f)` | `typed_rewrite` — HL=f, DE=record size |
| `01841h` | `TYPEDF` `reset(f)` | `typed_reset` — HL=f, DE=record size |
| `018AAh` | `TYPEDF` `close(f)` | `typed_close` — HL=f |
| `018D4h` | `TYPEDF` `read`/`write` | `typed_select` — HL=f, before element read/write |
| `018E6h` | `TYPEDF` `read(f, x)` | `typed_read_int` — HL=addr of destination |
| `0190Ch` | `TYPEDF` `write(f, x)` | `typed_write_int` — HL=addr of source |
| `01A79h` | `TYPEDF` `eof(f)` | `eof` — HL=f, result in bit 0 of L |
| `0143Fh` | `FIOW` `rewrite(f)` | rewrite text file |
| `01440h` | `FIO` `reset(f)` | reset text file |
| `014AAh` | `FIOW`/`FIO` `close(f)` | close file |
| `014FBh` | `FIOW` `writeln(f, v)` | select output file |
| `014EAh` | `FIO` `readln(f, v)` | select input file |
| `016BEh` | `FIO` `readln(f, s)` | read string; B=max length |
| `0167Eh` | `FIO` `readln(f, i)` | read integer |
| `016DBh` | `FIO` `readln` | skip to end of line |
| `01AA0h` | `HEXDUMP` `reset` (untyped `FILE`) | `untyped_reset` |
| `01DFAh` | `IORES` `iores` | `iores` — error code in HL (0 = ok) |
| `01C53h` | `OVL` overlay call (via `01F1Eh` trampoline) | `overlay_load` — HL=overlay index, DE=file number; builds BDOS FCB at FC5Ch |
| `01AE0h` | `HEXDUMP` `close` (untyped `FILE`) | `untyped_close` |
| `01AEEh` | `HEXDUMP` `blockread(f, buf, 1, n)` | `blockread` — count and result address on stack |
| `0150Ch` | `HEXDUMP`/`INSTALL` `readln` from `input` | `input_select` — HL=(0211Eh), before `016BEh` |
| `0150Dh` | `INSTALL2` readfn (@5F17, org `read(s)`) | `read` from `input` — same select as `0150Ch` but **differ by 1**: 0150C=readln, 0150D=read (VERIFIED-BINARY 2026-12-25; do not confuse) |
| `005C0h` | `SET`/`SETOPS` | `set_clear_acc` — clear set accumulator |
| `005D0h` | `SET` assignment | set one bit |
| `00651h` | `SET`/`SETOPS` | `set_store` — store accumulator into variable |
| `0059Ch` | `SET`/`SETOPS` | `set_load` — load set operand into 32-byte accumulator at SP-0x20 (BC = offset/count descriptor) |
| `01359h` | `SETOPS` `a + b` | `set_union` |
| `01367h` | `SETOPS` `a - b` | `set_difference` |
| `01374h` | `SETOPS` `a * b` | `set_intersection` |
| `01390h` | `SET`/`SETOPS` | `set_test_result` — result -> boolean in bit 0 of L |
| `0056Bh` | `REAL` load | load real into alternate bank |
| `00610h` | `REAL` store | store alternate bank into variable |
| `00A25h` | `REAL` `+` | real add |
| `00A36h` | `REAL` `*` | real multiply |
| `00A3Bh` | `REAL` `/` | real divide |
| `017A9h` | `REAL` `writeln` | write real; width/precision on stack |
| `0078Ah` | `BITS` `shl` | left shift |
| `00792h` | `BITS` `shr` | right shift |
| `007C7h` | `BITS` `odd` | result in HL (0/1) |
| `01CDFh` | `PTR`/`ALLOC` `new`/`allocate` | `heap_alloc` — HL=addr of pointer var, DE=byte count |
| `01CFCh` | `PTR` `mark(m)` | save heap pointer |
| `01D02h` | `PTR` `release(m)` | restore heap pointer |
| `00734h` | `ARITH` | integer multiply (DE = left, HL = right) |
| `0074Eh` | `ARITH` | integer divide |
| `0077Fh` | `ARITH` | integer mod |
| `005DAh` | `SETOPS` `[1..3]` | `set_fill_range` — fill accumulator from low (HL) to high (HL) bound |
| `006C7h` | `REALIO` `x = y` | `real_eq` — result in bit 0 of L |
| `006DAh` | `REALCMP` `<>` | `real_ne` — result in bit 0 of L |
| `00701h` | `REALCMP` `<=` | `real_le` — result in bit 0 of L |
| `006EDh` | `REALCMP` `>=` | `real_ge` — result in bit 0 of L |
| `00715h` | `REALIO` `x > y` | `real_gt` — result in bit 0 of L |
| `00728h` | `REALCMP` `<` | `real_lt` — result in bit 0 of L |
| `008A7h` | `STRBUILT` `copy` | `str_copy` |
| `008DFh` | `STRBUILT` `len` | `str_len` — result in HL |
| `00A2Eh` | `OPSREAL` `x - y`, `MATHFN` `abs(x - 3.0)` | `real_sub` — real subtraction; `abs` is this call followed by `res 7,b` (clear sign bit), not a separate routine |
| `00C39h` | `MATHFN` `int` | `real_int` — returns real |
| `00C82h` | `MATHFN` `sqrt` | `real_sqrt` |
| `00CBBh` | `REALIO` `cos(x)` | `real_cos` |
| `00CC3h` | `REALIO` `sin(x)` | `real_sin` |
| `00D67h` | `REALIO` `ln(x)` | `real_ln` |
| `00DF2h` | `REALIO` `exp(x)` | `real_exp` |
| `00E82h` | `MATHFN` `arctan` | `real_arctan` |
| `01044h` | `REALINT` int constant in real expr | `int_to_real` — integer in HL -> real in alternate bank |
| `0150Ch` | `REALIO` `readln(real)` | `select_input` — HL = variable address |
| `01DF3h` | `BIOSIO` `bios`/`biosb` | `bios_call` — jump-table dispatch from (0001h), function number in DE |
| `00A33h` | `REALIO` `sqr(x)` | `real_sqr` |
| `016A2h` | `REALIO` `readln(real)` | `read_real` |
| `01D57h` | `VALREAL` `val` (real target) | `val_real` |
| `00640h` | `CROSSREF` `fill` (record field) | `fill` — current-string form: `CALL 00579h` then `LD B,32h`, fills with spaces |
| `00701h` | `REALCMP` `<=` | `real_le` — result in bit 0 of L |
| `0071Ah` | `STRCMP` `>` | `string_gt` — result in bit 0 of L |
| `0072Dh` | `STRCMP` `<` | `string_lt` — result in bit 0 of L |
| `00879h` | `STRBUILT` `+` (concat) | `str_concat` — already named; see STRBUILT |
| `008EEh` | `STRBUILT` `pos` | `str_pos` — result in HL |
| `01816h` | `EOFDBG` `eof(f)` | `text_eof` — result in bit 0 of L |
| `01D0Ah` | `CROSSREF` `freemem` | `memavail` — free bytes in HL (signed) |
| `00677h` | `INSTALL` | current-string set from (HL, B): HL = field address, B = length; then `017DAh` prints it |
| `009DEh` | `CHARCAT` `s := 'x' + c` | char-to-string conversion before `+` (00879h) |
| `01674h` | `READBYT` `read(c)` | `read` (char) — HL = address of destination |
| `01A05h` | `FILEOPS` `seek(f, 1)` | `seek` — f address on stack, element index in HL |
| `01AEAh` | `BLKWRT` `blockwrite(f, buf, 4, n)` | `blockwrite` (untyped file) |
| `01B69h` | `UNTSEEK` `seek(f, 1)` | `seek` (untyped file) — f address on stack, element index in HL |
| `01D58h` | `STRBUILT` `val` | `str_val` |
| `01DB2h` | `FILLT` `fill(s, 5, 'X')` | `fill` — dest address and length on stack, data char in HL |
| `01DC8h` | `MISC1` `move` | `move` — dest and source addresses on stack, length in HL |

Next: disassemble each target once a specimen isolates it
(e.g. `writeln` of a literal vs a variable).

## Validation against the full distribution (2026-12-23)

`org/HEXDUMP.PAS` (819 bytes code) and `org/QSORT.PAS`
(654 bytes) compile cleanly with `ppas_mem` and use
exactly the patterns documented above (procedure
save/restore, comparison + `BIT 0,L`, array
addressing, `0068Bh` correctly absent under `{$R-}`).
New targets found there are listed above as
HYPOTHESIS where the source context alone does not
pin the contract.

## Turbo Pascal 3 research (2026-12-23, web research)

Verdict: **no Z80/CP/M-80 Turbo Pascal 3 disassembly with a
named runtime symbol table exists** in the sources found.
The major TP3 disassemblies (pcengines.ch SCG, ashdnazg/obrut,
simonw/tools) are all **DOS/8088 x86** — their address->name
tables must not be transplanted to Z80. The historical
lineage is real (COMPAS Pascal -> Borland Turbo Pascal,
PolyPascal renamed July 1984, v3.10), but **shared runtime
bytes/addresses between PolyPascal-80 V3.10 and Turbo
Pascal 3 CP/M are unverified** and must not be assumed.

Usable sources, hypothesis generation only (HYPOTHESIS until
confirmed by a PolyPascal-80 specimen):

- `pleumann/pasta80` — clean-room Z80/CP/M Turbo Pascal
  3.0-compatible compiler; open-source `rtl/` with named Z80
  routines (`__int16_eq`, `__mul16`, `__sdiv16`, `__strcmp`,
  ...) and `docs/rtl-reference.md`. Independent
  reimplementation, not a TP3 map: addresses/bytes do not
  transfer.
- `hansolovkarlsson/Z80` — real TP 3.01A for CP/M-80
  (`TURBO.COM`/`TURBO.OVR`) plus a language reference:
  library-surface checklist, no disassembly.
- `google/magika` — fingerprint discriminator: TP3 CP/M
  `.COM` starts `jp 0x20E2; call ...` vs PolyPascal-80's
  user code at `0x1F01`; a TP3 compile would not match the
  PolyPascal prefix.

Possible future test: compile one minimal specimen with real
TP 3.01A CP/M-80 and byte-compare the first ~8 KiB against
PolyPascal-80 output. Cheap and decisive; not yet done.

| `00C70h` | `MATHFN` `frac` | `real_frac` — returns real |
| `0101Ah` | `MATHFN` `trunc` | `real_trunc` — returns integer |
| `0100Ch` | `MATHFN` `round` | `real_round` — returns integer |

| `00879h` | `STRBUILT` `+` (concat) | `str_concat` |
| `0092Fh` | `STRBUILT` `delete` | `str_delete` |
| `0095Ch` | `STRBUILT` `insert` | `str_insert` |

| `00706h` | `STRCMP` `<=` | `string_le` — result in bit 0 of L |
| `006F2h` | `STRCMP` `>=` | `string_ge` — result in bit 0 of L |
| `006DFh` | `STRCMP`/`STREQ` `<>` | `string_ne` — result in bit 0 of L |

| `01D21h` | `STRCONV` `str` | `str_real` — width 18, precision 0FFFFh on stack |

| `007BCh` | `SCALAR` `abs(-5)` | `abs` (integer, arg in HL) |
| `00732h` | `SCALAR` `sqr(5)` | `sqr` (integer, arg in HL) |
| `0127Ch` | `MISC1` `pwrten(3)` | `pwrten` (arg in HL, real result in alternate bank) |
| `01DACh` | `MISC1` `randomize` | `randomize` (no arguments) |
| `00FF0h` | `MISC1` `random` | `random` (real, result in alternate bank) |

| `01A8Dh` | `FILEOPS` `length(f)` | `length` (file) — HL = f, result in HL |
| `01B8Dh` | `FILEOPS` `erase(f)` | `erase` — HL = f |
| `01D22h` | `STRINT` `str(42, s)` | `str` (integer form) |

| `01DE1h` | `CRT1` `gotoxy(10, 5)` | `gotoxy` (x, y in HL on stack); codegen `ld hl,y; push hl; ld hl,x; call 01de1h` (y pushed first) |
| `000B0h` | `CRT1` `keypress` | `keypress` — direct BIOS jump-table call (offset 0xB0, input-available check) |
| `0180Ch` | `EOLN1` `eoln(f)` | `eoln` — result in bit 0 of L |
| `01B9Fh` | `REN1` `rename(f, 'fl2.txt')` | `rename` — f address on stack, name embedded |
| `01CD5h` | `OVD1` `ovdrive(1)` | `ovdrive` (drive in HL) |
| `019D5h` | `FLUSH1` `flush(f)` | `flush` (typed file) |

| `01A9Fh` | `BLKWRT` `rewrite(f)` (untyped) | `rewrite` (untyped file) |

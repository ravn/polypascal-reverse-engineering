# Distribution validation (2026-12-23)

Question: can all codegen patterns from the demo programs in `org/` be
recognized against the catalogue? Answer: most, but not all. DATABASE
does not compile with the supplied V3.10 binary at all.

| Program | Build | Result |
|---|---|---|
| HEXDUMP | `ppas_mem` | **0-diff reconstructed 2026-12-25**: decompiled `HEXDEC.PAS` recompiles to 393/393 identical base-normalized instructions and a byte-identical disk `.COM` (`samples/generated/HEXDEC.COM` == `HEXDUMP.COM`, sha256 `48465d2d...`). Decompiler patterns: A+ frames, CONST char arrays in the code image, `{$I-}` around file ops, `halt` in IF bodies, FILE vs text file types. |
| DMDEC (DATMAN host) | `ppas_mem` | **Reconstructed 2026-12-25**: host `DMHOST.PAS` (CONSTs + `{$I DATMAN}`) decompiled to `DMDEC.PAS`; recompiles to 10752 B, per-procedure diff 21/23 clean (2 `iocheck` hunks are disassembler artefacts from embedded string literals; 1 `p_retn` hunk is the AT-alias prologue dropped by design). `samples/generated/DMDEC.COM` sha256 `101370c5...` (re-pinned 2026-12-25 after NPFKEY decompiler work). |
| AKDEC (ADDKEY host) | `ppas_mem` | **Reconstructed 2026-12-25**: host `AKHOST.PAS` (CONSTs + `{$I DATMAN}` + inlined `org/ADDKEY.PAS`) decompiled to `AKDEC.PAS`; recompiles to 12032 B, per-procedure diff 22/26 clean. Remaining divergences are semantically identical: `0x8621` 2 hunks are the same `JR NZ` slot-address decoder artefact as 7C54; `insert` 2 hunks are an LDIR source idiom (`ld de,imm` vs `push hl; ld hl,imm; pop de`) that 6 minimal probes could not reproduce from source shape; `search` hunks are `WITH pe DO` pointer deref-stores vs direct record-variable stores (alias window); 1 `p_updn` hunk is the AT-alias prologue. `samples/generated/AKDEC.COM` sha256 `b0d53719...` (re-pinned 2026-12-25). |
| DELDEC (DELKEY host) | `ppas_mem` | **Reconstructed 2026-12-25**: host `DELHOST.PAS` (CONSTs + `{$I DATMAN}` + inlined `org/DELKEY.PAS`) decompiled to `DELDEC.PAS`; recompiles to 13440 B, per-procedure diff 21/27 clean. Remaining hunks are documented idiom divergences: `iocheck` JR-decoder artefact, AT-alias prologue, 2 `ld bc,<locals size>` A- frame exit loads dropped by A+ normalization, 2 dropped pointer-alias copies (9363, A136 — accesses render through the target directly). `samples/generated/DELDEC.COM` sha256 `35111420...` (re-pinned 2026-12-25). |
| NPFDEC (NPFKEY host) | `ppas_mem` | **Reconstructed 2026-12-25**: host `NPFHOST.PAS` (CONSTs + `{$I DATMAN}` + inlined `org/NPFKEY.PAS`) decompiled to `NPFDEC.PAS`; recompiles to 13056 B, per-procedure diff 21/28 clean. Remaining hunks are documented idiom divergences: `iocheck` JR-decoder artefact, dropped pointer-alias copies, LDIR source idiom. `samples/generated/NPFDEC.COM` sha256 `1996bb1d...`. |
| INCDEC (INSTCRT host) | `ppas` | **Reconstructed 2026-12-24**: host `INCHOST.PAS` (INSTALL helpers + inlined `org/INSTCRT.PAS` verbatim + empty main) decompiled from fabricated `inchost2` memcode to `INCDEC.PAS`; recompiles to 21248 B (host 20992 B). Per-procedure diff: 18/19 procs ratio >= 0.82, several 1.000; remaining hunks are decoder artefacts (string tables decoded as NOP runs in `crt` 0x38B4) and dropped `buflen` prologue stores. New patterns: integer CASE via `JP NZ` to `ADD HL,DE` restore, char CASE `@n` labels, `buflen` builtin slot 0x00E1, CONST control-char string arrays (`^X` rendering), alias-slot record unification, LCA re-parenting of nested functions. `samples/generated/INCDEC.COM` sha256 `1255ba37...`. AKDEC re-generation after these changes differs by 44 lines (r_488/r_489 slot-sizing coin flips; pinned AKDEC retained). |
| QSORT | `ppas_mem` | recognized; `006CCh`/`00775h` HYPOTHESIs |
| CALC | `ppas_mem` (2,451 B at 8C5Ch) | 48 runtime targets; 19 unrecognized (real functions, string built-ins) |
| CROSSREF | `ppas_mem` (3,646 B at A4A8h) | 51 runtime targets; 15 unrecognized (`01D0Ah` HYPOTHESIS: `eof`) |
| INSTALL | `ppas` `P` (34,176 B; `C` gives Error 70 memory overflow) | 60 runtime targets below `1F01h`; 16 unrecognized (CRT family from INSTCRT) |
| INSTALL `C` without `PPAS.ERM` on disk | Error 70 still, but in `INSTCRT.PAS` line 279 instead of 163 — removing the error-message table frees memory, not enough here. Fall back to `P` (disk compile) when `C` overflows. |
| DATABASE | `ppas` and `ppas_mem` | **fails**: Error 4 (duplicate identifier) in `NPFKEY.PAS` line 16 (`VAR`), after `{$I DATMAN}`. Cause unproven; may be a V3.10 vs source-version mismatch. Do not assume. |

All unrecognized targets are listed in `analysis/runtime-routines.md`
as HYPOTHESIS with source context. The wrapper tools (`tools/ppas`,
`tools/ppas_mem`) now treat any `Error` in the log as failure, since on
a compile error PPAS drops into the editor (interactive by design).


## DATABASE Error 4 — RE-INVESTIGATED 2026-12-24 (earlier "one include" claim RETRACTED)

The 2026-12-23 conclusion below was wrong on two points, both re-verified
this session:
1. `work/TWOINC.compile.log` (single `{$I LIBONE}`) compiles cleanly — it
   always did; citing it as a two-include reproduction was an error.
2. `org/DATABASE.PAS` is byte-identical (SHA-256 `92e34776f…`) to the
   DATABASE.PAS on the JET80 developer work disk (Datamuseum
   Bits:30005923), which carries a compiled `DATABASE.COM` (24,448 B)
   beside it — so this exact source DID compile on real 1980s hardware.
   DATABASE.PAS is also NOT an edited file.

New measurements (cpmemu, this session, all files CRLF, includes present):
- First `{$I}` in a unit: always fine (TWOINC, DBL10, IBUF1).
- SECOND top-level `{$I}` in the same unit: deterministically `Error 4
  "Dubleret identifier"` at line 1 of the second file — even when that
  file is EMPTY or comment-only (TWD/TWE), so content and size are not
  the trigger. Line numbers/symptom are misleading; no such duplicate
  exists in the source.
- A NESTED chain (`{$I N1}` where N1 contains `{$I ONE2}`) plus a later
  top-level include compiles (TWB).
- `P` (compile-to-disk) leaves ~29 KB editor free (owner: `P` has more
  free space than `C`) — the failure is not raw exhaustion at these sizes.

Decisive test RUN 2026-12-24 (see `analysis/real-cpm-testbed.md`): real
CP/M 2.2 guest on z80pack's Z80 simulator. Outcome — (a) hypothesis (a)
"cpmemu BDOS bug" is FALSIFIED: real CP/M fails the same programs too;
(b) the failure SIGNATURES DIFFER between the two environments (TWD:
Error 4 vs silent stall; TWB: compiles vs opcode trap ED 2F; DBL10:
loads vs "File too big"). Same binary + same inputs + different crash
signature per environment => PPAS V3.10 reads uninitialised/out-of-range
RAM in its multi-include path and editor free-space check (mechanism:
HYPOTHESIS; the signature divergence: VERIFIED). This also explains the
real-hardware success: 1985 machines (JET80 disk with DATABASE.COM
24,448 B) had RAM contents that happened to be benign. DATABASE remains
uncompilable with this PPAS.COM under both environments; workaround for
analysis stays: inline includes (NK5) or DBL10 concatenation.

--- Historical text (kept for the record; claims 1-2 above supersede it) ---

Root cause (confirmed by minimal reproducers, 2026-12-23): V3.10 accepts
only ONE `{$I}` include per compilation unit. A second `{$I}` fails with
`Error 4` ("Dubleret identifier") attributed to the second include file.
Reproducer: `TWOINC.PAS` with `{$I LIBONE}` + `{$I LIBTWO}` fails at
`LIBTWO.PAS line 1`; with only `{$I LIBONE}` it compiles. `DATABASE.PAS`
uses four includes (`DATMAN`, `NPFKEY`, `ADDKEY`, `DELKEY`), so it cannot
compile with this `PPAS.COM` V3.10. The `AT` declarations, `^Z` padding,
and `{$A+,I-,R-}` directives in the includes are innocent (all tested
in isolation and compile). PolyFile 1.10 was evidently built with a
compiler permitting multiple includes (version skew), or DATABASE.PAS
was never built with V3.10. Workaround for analysis: inline the include
texts (NK5 compiles) or concatenate the modules into one file.

## Status (2026-12-23): pattern recognition in the complex programs

Call-target level: complete. Every call target seen in CALC,
CROSSREF, INSTALL, HEXDUMP and QSORT is now a named VERIFIED-BINARY
routine in `analysis/runtime-routines.md` (138 rows, 0 HYPOTHESIS).
DATABASE.PAS still cannot compile with V3.10 (single-{$I}-only rule,
see above) -- its patterns are only reachable by inlining the four
include files.

Block-level analysis aid: compile a {$U+} variant (e.g.
`samples/source/QSORTU.PAS`, QSORT + `{$U+}`). Each statement then
starts with `RST 38h`, delimiting statement blocks in the
disassembly; codegen is otherwise unchanged apart from the markers
(and shifted addresses). `tools/trace_u.py` patches the handler to a
32-bit counter at F000h and reports executed statements from a
memory dump: QSORTU executed 46,405 statements (33 markers; an
8-bit counter wrapped to 69, a 16-bit counter was insufficient in
principle for larger programs).

## Ctrl-Z (0x1A) handling (2026-12-23)

A `^Z` byte is treated as end-of-file by PPAS under cpmemu in both
the main source and include files. Probe `ZMID.PAS` (a `^Z` between
two statements) fails with Error 67 at the `^Z` line -- the program
is truncated there. Probe `ZINC.PAS` (single include `LIBZ` with
`^Z` before `CONST b`) fails with Error 45 in the main program --
`b` was never seen. The control (same include without `^Z`)
compiles. Whether the BDOS in cpmemu or PPAS itself enforces this
cannot be separated from these probes; what is verified is the
end-to-end behaviour. Consequences: the trailing `^Z` padding in
the `org/` modules is harmless (the loader stops at the first
`^Z`), and an earlier "the emulator does not append Ctrl-Z"
hypothesis was never actually tested -- the tests that seemed to
falsify it were confounded by the filename-length and
editor-size limits. Do not rely on `^Z` anywhere except as
trailing padding.

## $U+ analysis of all five demos (+ DATABASE, 2026-12-24)

| Program | $U+ variant | Code (bytes) | RST 38h markers |
|---|---|---|---|
| CALC | `CALCU.PAS` | 2,608 | 156 |
| CROSSREF | `CROSSU.PAS` | 3,871 | 222 |
| HEXDUMP | `HEXDUMPU.PAS` | 872 | 51 |
| QSORT | `QSORTU.PAS` | 689 | 33 |
| INSTALL | `INSTALLU.PAS` (via `P`) | 27,490 user bytes | 939 |
| DATABASE | `DBSWU.PAS` (wrapper + `{$U+}`) | 17,822 | 1,014 |

DATABASE $U+ variant (2026-12-24): `DBSWU.PAS` = DBSW wrapper with
`{$U+}` prepended; DBSBODY.PAS contains no `{$U}` directive so the
wrapper-level directive governs the whole program. Code grows
16,796 -> 17,822 B (memcode via `tools/ppas_mem DBSWU`, base
7BB8h); exactly 1,014 `RST 38h` statement markers (clean memcode
slice; a whole-COM raw scan overcounts: data-region 0xFF bytes
add ~10 false hits - count on disassembled `rst 38h` lines only,
z80dasm prints the `h` suffix). The `{$U+}` runtime handler at
01E04h (`CD 6C 02 7C B5 C8 3A EF`) is byte-identical to the other
programs' (flags.md claim VERIFIED for DATABASE too); prefix
diverges from the canonical build at 0x1E08, just past the
handler. Gotcha: the wrapper MUST end CRLF before `^Z` - without
the newline `{$I DBSBODY}` fails with Error 67 "line 0".

Spot checks: CALCU's first procedure entry (`CALL 00547h`) is
followed by `RST 38h` before the first statement (the `FOR`
setup), matching the placement rule in `analysis/flags.md`.
CROSSREF's $U+ variant initially failed with Error 67 "line 1";
root cause was the *filename* `CROSSREFU.PAS` (9 characters): PPAS
rejects source files with a basename longer than 8 characters
(Error 67, "Programmet kan ikke slutte her"). Renaming to
`CROSSU.PAS` (6 characters) compiles cleanly. The same rule
explains the first DATABASE_INLINE attempt (`DATABASE_INLINE.PAS`,
14 characters).

## DATABASE workaround: 3 inlined + 1 include (2026-12-23)

Inlining all four modules produces a 34,749-byte source that PPAS
refuses to load ("File too big" -- the editor has a source-size
limit; the threshold lies between 30,770 and 34,500 bytes). The
working split keeps the largest module as the single `{$I}` and
inlines the other three: `samples/source/DBL10.PAS` (NPFKEY,
ADDKEY, DELKEY inlined; `{$I DATMAN}` retained) compiles with `P`
to a 24,576-byte `DBL10.COM` and runs (banner + "Data files
missing. Create new files" prompt). A disassembly-based scan of
`DBL10.COM` finds 53 runtime call targets, all already named in
`analysis/runtime-routines.md` -- DATABASE adds no new patterns.
The opposite split (DATMAN inlined, DELKEY as include) fails with
Error 69 "Buffer overflow" at line 113, so the choice of which
module stays an include matters; inlining the large DATMAN
overflows a compiler buffer.

## DATABASE single-file, wrapper, and first binary analysis (2026-12-24)

Owner clarification: the "File too big" limit is free TPA (editor
buffer competes with codegen for it), and the goal is BINARY
ANALYSIS, not running the program. Two new routings compile the
DATABASE text with `P` (cpmemu), both to a 24,576-byte .COM
BYTE-IDENTICAL to DBL10.COM:

* `samples/source/DBS.PAS` - true single file (DATMAN inlined,
  Ctrl-Z EOF padding stripped from the fragment, whole-line
  comments/blank lines removed to fit the ~30 KB editor; `{$...}`
  directives MUST be kept - dropping `{$A+}`-class lines shifts
  codegen by 128 B; a `{$` sequence inside a comment is still
  parsed as a directive).
* `samples/source/DBSW.PAS` + `DBSBODY.PAS` - 48-byte wrapper with
  one `{$I DBSBODY}`; per the owner's TPA point the big body rides
  the include path so the editor stays nearly empty. This variant
  loads on real CP/M where the single file was "File too big"
  (real-cpm-testbed.md table).

First static analysis pass of the build (in-memory layout: Code
16,796 B @ 7BB2-BD4E, Data 6,253 B @ E493-FD00, Free 10,053 B):
8,449 linear-scan instructions, 17 procedures + 4 call trampolines,
53 distinct runtime targets / 804 calls (matches the earlier
DBL10.COM scan). Hottest runtime calls: 0579 set-current-string
x110, 0734 integer-multiply x102, 14DC writeln-prologue x70,
17DA write-string-var x68, 1DE1 gotoxy x56 - a menu UI over integer
arithmetic. Embedded PolyFile error strings ("PolyFile I/O Error",
"File", "Record", "Program terminated") are the NPFKEY/DATMAN
reporting layer. The decompiler resolves 16/17 proc exits; the
remaining gap is the literal-dense screen routine at ~A71F, where
inline string literals after `call 0058Ch` desync the linear scan
and the exit pattern (`LD BC,size; LD DE,base; JP 00561h`) is lost
(VERIFIED by disassembly; fix = literal-resync in collect_procs,
the known next step for full DATABASE reconstruction).

Canonical view = the STANDALONE .COM (what Ghidra loads; owner
asked for command-line analysis, not in-PPAS memdumps): all three
builds (dbs.com, DBSW.COM, DBL10.COM) hash-identical 00d6942d5,
24,576 B. Ghidra: raw binary at load 0x100; prefix 0x0100-0x1F00
(the 7,681-byte runtime), user code 0x1F01-0x609D (16,796 B),
initialized data tail 199 B. Origin VERIFIED-BINARY 2026-12-24:
`LD SP,0100h` (31 00 01) at file 0x1E01 and the startup stub
(`LD SP,0100h ... JP <main>`) match the dbswu startup pattern;
`LD HL,609Dh` in the stub gives the code end. CLI recipe: extract
file offsets 7681..24477 and `z80dasm -a -g 0x1F01` (z80dasm
prints lowercase hex - match accordingly). The earlier scan
figures (8,452 instr / 984 sites / 52+52 targets) were produced
from the superseded 0x1E0E origin and are STALE; the
marker-anchored CFG map in analysis/database-procedures.md is now
the authoritative structural view (45 marker-confirmed regions +
startup; all runtime helpers there are already named in the
139-routine catalogue). Hot-list from the stale scan (directional
only, counts unverified): 0579 set-current-string x110, 0734
integer-multiply x102, 14DC writeln-prologue x70, 17DA
write-string-var x68, 1DE1 gotoxy x56 - menu UI over integer
arithmetic. Note: the in-memory memcode.bin scan (earlier in this
section) relocates immediates and desyncs on inline literals, so
it over/under-counts; the marker-anchored CFG walk
(tools/db_procedure_map.py) is the reliable counter.

Re-verified 2026-12-23 with a falsification battery (specimens
`TW1`..`TW13`): the single-include limit is absolute in V3.10. A
second `{$I}` fails with Error 4 "Dubleret identifier" at line 1/2
of the second include whether it is sequential or nested inside
the first include, whether it defines a constant, a procedure, or
nothing at all (an empty, ^Z-only second include fails the same
way), and regardless of position (after PROGRAM, after CONST, or
separated by a TYPE section), ^Z termination, `.PAS` extension,
or drive prefix. A single include after CONST compiles (TW7), so
the limit is the *count*, not the placement. The hypothesis that
the second include is rejected because the first include does not
"end correctly" was also tested: first includes ending `END;` +
`^Z` (procedure-shaped, exactly like the real modules), one vs.
three `^Z` bytes, and a `{$A+,I-,R-}` flag directive inside the
first include all fail identically (TW10-TW13). Four `{$I}`
directives therefore cannot work with this PPAS.COM -- the
distribution's DATABASE.PAS presumably shipped for a compiler
that allowed several includes; the DBL10 split is the only route
that compiles with V3.10. A clean four-sequential-include test
(`SEQ4.PAS`, DATABASE layout: LABEL + CONST first, four
`^Z`-terminated includes in a row) likewise fails at the second
include (LB line 1).

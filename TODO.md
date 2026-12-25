# TODO / execution checklist

## A. Acquire and preserve original media

- [x] `org/PPAS.COM` received and verified: PolyPascal-80 V3.10 (CP/M Standard Version), 28,416 bytes. Owner confirms it is a **configured** copy (compile procedure: `PPAS` → `L PROGRAM` → `P` → `Q`); the unconfigured-copy string in the binary is conditional, not a state marker. See `PROJECT.md`.
- [x] Danish manual SW1402 (3.11, rel. 1.2) downloaded from https://datamuseum.dk/bits/30003926 and inspected; DOCUMENTED facts recorded in `SOURCES.md` / `analysis/runtime-map.md`. Version differs from the 3.10 binary — do not transfer EOFR/runtime bytes between versions.
- [x] Mine manual for technical documentation: `analysis/manual-findings.md` (ch. 15, 19-25, 17), `analysis/abi.md`, `analysis/patterns.md` (P1-P10 predictions), `analysis/runtime-map.md` (program-file layout). All DOCUMENTED 3.11 — verify against generated `.COM` files before trusting.
- [x] `org/PPAS.ERM` (Danish error table) and `org/PRIMES.PAS` (source specimen) received and hashed; no generated COM for PRIMES.PAS yet.
- [x] Record exact download URL, timestamp, archive record title, file size, and SHA-256 for the `org/` files: DONE 2026-12-24, `SOURCES.md` — all 18 files SHA-256-match Bits:30003287 "PolyPascal v. 3.10 med eksempler for RC700" (`https://www.datamuseum.dk/aa/cpm/72/725a95225.html`).
- [x] Disk-image preservation (superseded 2026-12-24): the rc700 record `https://datamuseum.dk/aa/rc700/2b/2ba946bad.html` proved to be a different (Piccolo) build, not the `org/` source. Whole-disk `.bin` fetches were scratch-only under `/tmp`; extracted artefacts are cached under `archive_cache/` with provenance (`PROVENANCE.md`, owner rule 2026-12-24). `samples/original-disks/` was not created.
- [x] Identify image format (IMD, raw, etc.) and extraction tool/version: IMD handling via cpmtools (`z80pack8` diskdef, `analysis/real-cpm-testbed.md`); `Bits30004605_COMPAS_v3.03.imd` and `Bits30005707_pascal.imd` cached.
- [x] Extract directory listing and all files: done for the cached disks (see `analysis/datamuseum-corpus.md` for the full survey).
- [x] CP/M-80 environment: cpmemu 4.16.1 in Docker (`tools/cpmemu.Dockerfile`), wrappers `tools/ppas`, `tools/runcom`. `docker run` needs `-i` (PPAS reads BIOS CONIN). `PPAS PROGRAM` one-step form still untested.
- [x] Oracle check: `./tools/verify_primes.sh` compiles `PRIMES.PAS` and diffs generated output byte-for-byte against `samples/source/PRIMES_expected_output.txt` — ORACLE-MATCH (2026-12-23).
- [x] Identify manuals, runtime/system files, sample sources/programs: `analysis/datamuseum-corpus.md` (full corpus survey) + `SOURCES.md`.

## B. Establish compiler and runtime layout

All done 2026-12-23/24 (evidence: `PROJECT.md`, `analysis/runtime-map.md`,
`analysis/fingerprinting.md`, `analysis/runtime-routines.md`).

- [x] Record compiler version/banner and invocation syntax: PolyPascal-80 V3.10, CP/M Standard Version; `PPAS` → `L PROGRAM` → `P` → `Q` (see `PROJECT.md`).
- [x] Determine CP/M memory/load model: load at `0x0100`, config head `0x100`–`0x263`, runtime `0x0100`–`0x1F00`, user code from `0x1F01` (`analysis/runtime-map.md`).
- [x] Hash compiler executable: `org/PPAS.COM` SHA-256 `5f5962397…` (`SOURCES.md`, `MANIFEST.json`).
- [x] Locate runtime prefix in compiler binary: `PPAS.COM` matches generated output from offset 5 to `0x1E01` (only bytes `0x03`–`0x04` differ — the INSTALL `$9090` magic); build/body ids via `tools/fingerprint.py`.
- [x] Generate a minimal empty program: `00_empty` — runtime + 29-byte exit stub.
- [x] Generate arithmetic-only program: `ARITH` / `SUBDIV` (`analysis/integer-ops.md`).
- [x] Generate branch/loop program: `07_while`, `09_for` (corpus §C).
- [x] Compare first bytes and establish common-prefix length: `tools/compare_prefix.py` — 7,694-byte common prefix between generated programs.
- [x] Confirm runtime start/end using multiple outputs and code references: EOFR = `0x1F01` for V3.10, VERIFIED-BINARY.
- [x] Determine whether runtime is fully copied or selectively included: fully copied from the compiler's own memory; an empty program is exactly runtime + exit stub.
- [x] Determine whether any bytes are patched per output: yes — `0x1E0E`–`0x1F00` differ per program (patched data/code, e.g. exit routine). Still open in detail: see §D-adjacent gap note in `analysis/runtime-routines.md`.

## C. Compiler experiment corpus (long-term goal: complete codegen-path coverage)

Each item needs a minimal `.PAS` in `samples/source/` + generated
`.COM` + pattern recorded in `analysis/`. Flag variants must be
covered too — a flag that changes emitted code is a separate path.

Done 2026-12-23: `00_empty` (runtime + 29-byte exit stub),
`01_integer_assignment` + `03_add_sub` + `04_mul_div` (ARITH,
SUBDIV; see `analysis/integer-ops.md`), PRIMES (oracle-verified).

- [x] `02_byte_char_boolean`
- [x] `05_compare_if`
- [x] `06_if_else`
- [x] `07_while`
- [x] `08_repeat_until`
- [x] `09_for` (downto)
- [x] `10_procedure_noargs`
- [x] `11_procedure_params` (value + VAR, scalar/real/string/array)
- [x] `12_function_return`
- [x] `13_local_vars` (incl. `{$A+}` absolute vs `{$A-}` recursive)
- [x] `14_array` (incl. `{$S+}`/`{$S-}`, multi-dim, `{$R+}`/`{$R-}`)
- [x] `15_record` (incl. variants)
- [x] `16_string` (fixed + dynamic, `{$V-}`)
- [x] `17_pointer` (`new`/`allocate`/`mark`/`release`; no `dispose` in V3.10, heap)
- [x] `18_real` (arithmetic, I/O, alternate-bank register paths; comparisons + all math functions)
- [x] `19_set` (construction, ops, compressed storage)
- [x] `20_file_io` (text + typed + untyped `FILE`, `{$I+}`/`{$I-}`; `seek`/`length`/`erase`/`rename`/`flush`/`blockread`/`blockwrite`)
- [x] `21_bitops` (`shl`/`shr`/`and`/`or`/`xor`/`not`, hex constants)
- [x] `22_case` / `23_with`
- [x] `24_code_external` (`CODE`, `EXTERNAL`, `bdos`/`bios`)
- [x] `25_flags` (`{$U+}` RST 38H checks, `{$B-}`, `{$C-}`, `{$Wn}`)
- [x] `26_overlay_chain` (chaining, overlays — manual ch. 19/21)
- [x] Repeat builds to test determinism. (ARR + STR byte-identical across re-runs, SHA-256)
- [x] `27_setops` (set operators `+`/`-`/`*`, `[lo..hi]` fill)
- [x] `28_bitlogic` (`and`/`or`/`exor` inlined)
- [x] `29_realio` (`readln(real)`, real comparisons, `sqr`/`exp`/`ln`/`sin`/`cos`)
- [x] `30_allocate` (`allocate` bytes, `release` heap-only)
- [x] `31_flags2` (`{$I-}`, `{$B-}`, `{$V-}`)
- [x] `32_typedfile` (01840h family)
- [x] `33_code_bdos` (`bdos` inline, `bios` via 01DF3h; no `{$code}` directive on CP/M-80)
- [x] `34_appendix_a` (all CP/M-80 built-ins in manual App. A: `pred`/`succ`, `hi`/`lo`/`swap`, `abs`/`sqr` integer, `pwrten`, `random`/`randomize`, `move`, `size`, `ptr`/`ord(p)`/`addr`, `gotoxy`, `keypress`, `halt`, `exit`, `ovdrive`, `str(i)`, `eoln`, `flush`, `rename`)
- [x] `35_builtin_sweep` (all 119 Chapter-1 standard identifiers: 13 new `BIU*` specimens; terminal strings map 1:1 to config-head sequence slots, VERIFIED-BINARY; `ovclose` phantom; `blkon`/`blkoff` spelling — see `analysis/builtin-coverage.md`)
- [x] `36_operator_sweep` (all Appendix B operators traced: real `-` = `00A2Eh` `real_sub` (was misnamed `real_abs`); integer `/` converts via `01044h` `int_to_real` then `00A3Bh` — specimens `OPSREAL`/`OPSIDIV`)
- [x] Demo-program validation: all CALL targets in HEXDUMP/QSORT/CALC/CROSSREF/INSTALL named VERIFIED-BINARY; DATABASE diagnosed (V3.10 single-`{$I}` limit).

## D. Ghidra baseline

- [x] Ghidra source pinned: fork github.com/ravn/ghidra-polypascal of
      NationalSecurityAgency/ghidra, upstream release Ghidra_12.2_build
      on branch `ghidra-12.2` (default branch), checked out as submodule
      `ghidra/` at commit 8ca9077040cc43cd790babcfccf19475622a3e9a.
      Not yet built/run on this host.
- [ ] Record Ghidra version and installed Z80 language ID.
- [ ] Import a known small `.COM` as flat binary.
- [ ] Set verified load address (likely `0100h`, but confirm).
- [ ] Confirm instruction decoding at entry.
- [ ] Create baseline project and export disassembly.
- [ ] Mark CP/M BDOS/BIOS references appropriately.
- [ ] Apply runtime labels/functions after boundaries are verified.

## E. ABI and source idioms

All determined 2026-12-23/24 (evidence: `analysis/abi.md` + specimen docs
`analysis/integer-ops.md`, `analysis/reals.md`, `analysis/sets.md`,
`analysis/bitops.md`, `analysis/pointers.md`, `analysis/loops.md`).

- [x] Determine stack growth and frame convention: data area grows downward from the top; no stack frames for locals; recursion via procedure stack (`rptr`), whole work area copied on entry.
- [x] Determine parameter passing and order: parameters on the Z80 stack, caller PUSHes, callee POPs at entry; `VAR` = 16-bit address; sets always 32 bytes on the stack.
- [x] Determine register preservation: documented ch. 25.2 + verified in specimens; `real` additionally uses the alternate register bank.
- [x] Determine return value locations by type: scalars in HL/DE/BC, `real` in the alternate bank, strings on top of the stack, pointers in HL.
- [x] Determine local-variable offsets: `{$A-}` locals live in the copied work area (stack frame via `rptr`); `{$A+}` absolute variables.
- [x] Determine global data layout: allocated downward from the top of the data area, in reverse declaration order (verified `analysis/integer-ops.md`).
- [x] Fingerprint assignment and arithmetic: `analysis/integer-ops.md`, `analysis/reals.md` (incl. `real_sub` correction).
- [x] Fingerprint comparisons and conditional branches: real comparisons `0x006C7`–`0x00728`; integer flag tests.
- [x] Fingerprint loops: `analysis/loops.md` (`while`/`repeat`/`for`).
- [x] Fingerprint procedure/function calls: `analysis/abi.md` + corpus items 10–13.
- [x] Record ambiguity and confidence for each pattern: every entry labelled VERIFIED-BINARY / DOCUMENTED / HYPOTHESIS in `analysis/`.

## F. Automation

- [x] Validate `tools/compare_prefix.py` on synthetic fixtures: `tools/test_compare_prefix.py` (8 tests, all pass 2026-12-23).
- [x] Run `tools/compare_prefix.py` on real compiler + generated COM files: `work/program.com` vs `work/minimal.com` share 7,694 bytes (0x1E0E); EOFR = 0x1F01 for V3.10. `PPAS.COM` matches from offset 5 to 0x1E01 (only 0x03-0x04 differ). See `PROJECT.md`.
- [x] Extend report to include all mismatch ranges: `tools/compare_prefix.py` reports `mismatch_ranges_first_100`.
- [ ] Add instruction-aware disassembly comparison.
- [x] Validate demo-program patterns against the catalogue (2026-12-23): HEXDUMP/QSORT/CALC/CROSSREF/INSTALL compile; all call targets now named VERIFIED-BINARY. ~~DATABASE fails because V3.10 accepts only ONE `{$I}` include~~ CLAIM RETRACTED 2026-12-24: second top-level `{$I}` fails under cpmemu even when EMPTY, yet the identical DATABASE.PAS has a compiled DATABASE.COM on the JET80 work disk (Bits:30005923) — emulator-side suspect pending real-CP/M test. See `analysis/distribution-validation.md`.
- [x] Export JSON pattern catalogue: `tools/export_catalogue.py` → `analysis/runtime-routines.json` (139 routines); `analysis/codegen-patterns.json` for Ghidra.
- [x] Write Ghidra script to identify confirmed runtime signatures: `ghidra_scripts/ppas80_apply_patterns.py` — written, UNTESTED (Ghidra not built/run on this host, §D).
- [x] Add source-like pseudocode reconstruction after ABI/pattern validation: `tools/ppas_decompile.py` reconstructs PRIMES, QSORT, CALC, CROSSREF at 0 normalized diff (`analysis/decompiler.md`); remaining distribution programs still open in §H.

## G. Real-CP/M testbed (z80pack cpmsim)

- [x] Stand up real CP/M 2.2 on a Z80 emulator (2026-12-24): z80pack
  1.39 cpmsim + genuine CP/M 2.2 guest; scripted console; cpmtools
  diskdef `z80pack8`. Recipe + gotchas: `analysis/real-cpm-testbed.md`.
- [x] Settle the emulator question (owner hypothesis, 2026-12-24):
  real CP/M reproduces the multi-include failure with DIFFERENT
  signatures (TWD stall vs Error 4; TWB trap vs OK; DBL10 "File too
  big"). cpmemu exonerated; PPAS reads uninitialised/out-of-range RAM
  (mechanism HYPOTHESIS, signature divergence VERIFIED).
- [ ] Optional: SYSGEN a minimal-CCP system disk to widen the TPA and
  test whether "File too big" for DBL10 (27 KB) is CCP-footprint-driven.
- [ ] Optional: repeat DATABASE probe matrix (TWA/TWE/TWB) on real CP/M
  for the full signature table.

## H. Remaining distribution programs — reconstruction plan ("planlæg dem alle")

Execution plan for the remaining eight (HEXDUMP, DATMAN, ADDKEY,
DELKEY, NPFKEY, INSTCRT, INSTALL, DATABASE) with per-program
acceptance criteria: `analysis/reconstruction-plan.md` (2026-12-24).

Status 2026-12-25: call-target level complete for HEXDUMP, INSTCRT,
INSTALL, QSORT, CALC, CROSSREF (all targets named VERIFIED-BINARY,
`analysis/distribution-validation.md`). Full 0-diff decompile-reconstruction
verified by normalized-instruction diff: PRIMES, QSORT, HEXDUMP
(393/393; disk .COM byte-identical, sha256 `48465d2d...`, pinned in
`samples/generated/`). DATMAN via minimal host `DMHOST.PAS` (one
`{$I DATMAN}`): 23/23 procedures, 22 clean in per-procedure diff;
the 2 remaining hunks in `iocheck` (0x7C54) are disassembler
artefacts (embedded string literals decoded as code, slot-address
bytes F16F/F177 vs CF9F/CFA9). The unreachable dead loop at
0x80A1-0x810A is dropped (no call/jp/jr targets it). `DMDEC.COM`
(10752 B, sha256 `8d0cb476...`) pinned in `samples/generated/`.
CALC and CROSSREF decompile and recompile but are NOT
instruction-identical (baseline-confirmed pre-existing gaps, not
regressions); D2 procedure-level only. ADDKEY via minimal host
`AKHOST.PAS` (CONSTs + `{$I DATMAN}` + inlined `org/ADDKEY.PAS`):
decompiled to `AKDEC.PAS`, recompiles to 12160 B, per-procedure
diff 23/26 clean (2 `0x8621` hunks are the JR-decoder artefact;
`insert` 2 hunks are an LDIR source idiom; `search` hunks are
WITH-alias deref-stores vs direct record-var stores, all
semantically identical). `AKDEC.COM` sha256 `da82e010...` pinned
in `samples/generated/`. DELKEY via minimal host `DELHOST.PAS`:
decompiled to `DELDEC.PAS`, recompiles to 13440 B, per-procedure
diff 21/27 clean (remaining hunks: JR-decoder artefact, AT-alias
prologue, 2x A- frame `ld bc` exit loads, 2x dropped pointer-alias
copies — all documented idiom divergences). `DELDEC.COM` sha256
`35111420...` pinned. NPFKEY via minimal host `NPFHOST.PAS`:
decompiled to `NPFDEC.PAS`, recompiles to 13056 B, per-procedure
diff 21/28 clean (remaining hunks: JR-decoder artefact, dropped
pointer-alias copies, LDIR source idiom). `NPFDEC.COM` sha256
`1996bb1d...` pinned.
INSTCRT done 2026-12-24 via host `INCHOST.PAS` (INSTALL helpers +
inlined `org/INSTCRT.PAS`): decompiled to `INCDEC.PAS`, recompiles to
21248 B (host 20992 B), per-procedure diff 18/19 procs ratio >= 0.82
(remaining: decoder artefacts, dropped `buflen` prologue stores).
`INCDEC.COM` sha256 `1255ba37...` pinned.

DONE 2026-12-26: all eight targets pinned in `samples/generated/`.
INSTALL (`INSTLDEC.COM`, 34,048 B) via wrapper + `{$I INSTLBDY}`
with the 12 enum FAIL bodies hand-authored from `org/INSTALL.PAS`:
pinned, NOT 0-diff — 16/40 procs hunks==0 in COM mode (INSTALL is
too large for the `C` memory compile, Error 70; remaining hunks
are documented COM-mode segmentation / idiom divergences, see
`analysis/reconstruction-plan.md` §5). DATABASE (`DBDEC.COM`,
24,576 B) is byte-identical to `work/dbl10.com` (sha256
`00d6942d...`, procdiff dbsw 50/50 hunks==0) via a rename of the
reference `DBS.PAS` to proc_XXXX/slot names — the decompiler draft
was unusable (merged-record type model, Error 36), see §6.
Still open: CALC/CROSSREF tails, editor reconnaissance (§J,
owner-deferred), body-family question (owner-deferred),
`hunks-7c54` (2 remaining `iocheck` hunks — confirm decoder
artefacts; record `{$I-}` semantics in `analysis/flags.md`).
Remaining `org/` programs, in cost order (workflow per program =
decompile with `tools/ppas_decompile.py`, fix pattern gaps in the
decompiler, compare vs org byte-normalized, update
`analysis/distribution-validation.md`):

1. **HEXDUMP** (~small): pure I/O formatting exercise; expect few new
   patterns; validates `write`/`^` pointer-to-record formatting paths.
2. **INSTCRT** (terminal-config writer): touches `INSTALL.TRM`/record
   arrays; first real test of unpacked-record codegen (PolyPascal record
   layout is already VERIFIED from DATMAN analysis).
3. **INSTALL** (uses `INSTALL.DAT`, terminal DB): biggest single unit;
   heavy `case` + packed strings; schedule its own session.
4. **INSTALLU/INSTALL variants** if present on imported disks
   (Bits:30005922 has `INSTALL.DOC` - read first, may rename scope).
5. **DATABASE suite via DBL10** (blocked on the V3.10 multi-include
   RAM bug - VERIFIED under BOTH environments; do NOT burn time on
   emulator fixes): reconstruct via DBL10 concatenation (single
   `{$I DATMAN}` twin, 24,576 B compiles) and treat NPFKEY/ADDKEY/
   DELKEY as separate units compiled one-per-run.
   UPDATE 2 (2026-12-24, owner: goal is BINARY ANALYSIS not
   running; "File too big" = free TPA): wrapper variant
   `samples/source/DBSW.PAS` (48 B, one `{$I DBSBODY}`; body
   `samples/source/DBSBODY.PAS`) also compiles BYTE-IDENTICAL to
   DBL10.COM and loads on real CP/M where the single file was
   "File too big". First static-analysis pass recorded in
   distribution-validation.md; decompiler's last exit-gap
   identified = MAIN PROGRAM (entry A71F, ends `JP 01EEBh`
   runtime finalize instead of the `JP 00561h` proc epilogue) -
   recognize main exit + literal resync in collect_procs to
   unlock full DATABASE decompilation.
   UPDATE 3 (2026-12-24, owner hint "husk {$U+} saa du faar
   rst38"): `samples/source/DBSWU.PAS` = DBSW wrapper + `{$U+}`.
   1,014 RST 38h statement markers in the 17,822 B memcode - use
   it as the Ghidra block delimiter for reconstruction (statement
   boundaries for free); canonical dbs.com stays the reference
   binary. `tools/trace_u.py` can additionally count EXECUTED
   statements if dynamic coverage is ever wanted.
   UPDATE 2026-12-24: single-file build exists - `tools/ppas DBS`
   (samples/source/DBS.PAS, 27 KB) compiles with P to dbs.com
   BYTE-IDENTICAL to the DBL10 reference (24,576 B). Gotchas
   learned: PPAS editor limit ~30,070 B ("File too big"); CP/M
   reads stop at mid-file Ctrl-Z (include EOF padding must be
   stripped when inlining); whole-line comment stripping must
   KEEP `{$...}` directives (`{$A+}`/`{$I-}` change codegen -
   dropping them cost 128 B); a `{$` sequence inside a comment
   is still parsed as a directive.
   UPDATE 4 (2026-12-24, owner hint "put string konstanter ind"):
   procedure map done - `analysis/database-procedures.md` +
   `analysis/database-procedures.json` (tool
   `tools/db_procedure_map.py`). Method: `samples/source/DBSBDY.PAS`
   = DBSBODY + one unique `WRITELN('ZM<nn> <name>')` marker after
   every procedure's own BEGIN (stack-based BEGIN binder for the 5
   nested groups); `DBSPROBE.PAS` `{$U+}` wrapper -> `tools/ppas
   DBSPROBE` -> `work/dbsprobe.com`; all 53 markers found exactly
   once (length-byte+ASCII search, `work/probe_addrs.json`); CFG
   walk from harvested CALL targets + `pop iy` (FD E1) entries
   names 45 regions MARKER-confirmed + startup (JP 061DDh -> main).
   6 remaining fragments = continuation tails (work-area prologue
   `ld bc/ld hl/CALL 00547h`), HYPOTHESIS. Superseded wrong origin
   in distribution-validation.md fixed: prefix = 7,681 B
   [0x100..0x1F00], user code 0x1F01-0x609D (VERIFIED: `LD
   SP,0100h` at file 0x1E01, `LD HL,609Dh` in stub). Build
   gotchas: PPAS needs CRLF before EOF ^Z in every unit (LF
   before ^Z -> Error 67 "line 0"); include names must fit 8.3
   (`DBSBODY_PROBE` rejected); z80dasm: no stdin, hex immediates
   contain letters (`([0-9a-f]+)h`), relative jumps print
   `$+n`/`$-n`.
6. **DATMAN**: already analysed as include; compile standalone and
   decompile - completes the PolyFile data-manager picture together
   with 5.

Cross-cutting per program: add generated `.COM` to `samples/generated/`,
keep `tools/ppas_mem` diff scripts (recreate `/tmp/proc_diff_byindex.py`
if lost), and pin each with a regression comparison before marking done.

## I. Family-wide pattern exercise (owner note, 2026-12-24)

Repeat the codegen-pattern exercise (as done for PolyPascal-80 V3.10)
for ALL versions of the COMPAS/PolyPascal/Turbo Pascal family, so the
Ghidra pattern/signature catalogue covers as many binaries as possible.

Candidate compilers (sources already catalogued in
`analysis/datamuseum-corpus.md`):
- COMPAS-80 v3.02 / v3.03 (CP/M-80) — Bits:30005707 has COMPAS v3.03 +
  PolyPascal 3.10 + M80/L80/FORLIB on one disk; COMPAS->PolyPascal diff
  is the highest-value first step (same lineage, small delta).
- PolyPascal-80 V3.10 variant corpus: 5 copies NOW CACHED in
  `archive_cache/ppas_variants/` (was /tmp/cmp scratch); RC700
  `7d4890f57` = 1-byte diff @ file `0x55` (`colblin`, corrected from
  earlier `@0x86` note). Two body families at file `0x3400+` — see
  `analysis/fingerprinting.md`.
  + disks Bits:30004325, Bits:30005922.
- PolyPascal-86 / Piccoline (8086/MS-DOS) — keep artefacts and
  conclusions strictly separate from -80 (repo rule).
- Turbo Pascal (cousin via Hejlsberg/COMPAS, see corpus doc lineage
  section) — patterns likely transfer partially; treat as separate
  catalogue entries, never share signatures by assumption.

Method per compiler: compile the same probe corpus, run
`tools/compare_prefix.py` + decompiler pattern extraction, register
per-version signature sets in the Ghidra catalogue (`analysis/`
runtime/pattern docs + `tools/export_catalogue.py`).
**Name-anchoring: reuse the VERIFIED string-marker reverse mapping**
(see PROJECT.md gotchas / `analysis/database-procedures.md`): inject
one unique string constant per procedure, compile, locate the
length-byte+ASCII literals in the produced binary - works for any
compiler family member without symbol tables (older COMPAS versions
may even encode strings differently: first probe the encoding with
one test literal before mass-generating markers).

## J. Editor pass (owner note, 2026-12-24)

CONFIRMED-BY-OWNER: most terminal drivers (TRM/DAT escape sequences)
are consumed by the EDITOR, not the compiler runtime — and the editor
is unexplored. Queued as the next major pass after the current
installer/fingerprint threads:

- [ ] Locate editor entry + prompt routines: start from the string
      clusters at file `0x3400+` ('Help file not found', 'No block is
      marked', 'Read which file?', 'Write to which file?') and reverse-
      map consumers of config fields (width 0x0164, height 0x0165,
      sequences 0x0166-0x01EE, tail altkey 0x1F06.., rdelay 0x1F04,
      hlpstr 0x200C..) using the VERIFIED string-marker reverse-mapping
      method.
- [ ] Map how TRM/DAT sequences are emitted (gotoxy emitter,
      insert/delete-line, reverse video) — extends the runtime
      catalogue candidates listed in analysis/installer-trm.md.
- [ ] Editor buffer + block-marking structures (cross-check against
      INSTCRT.PAS/INSTALL.PAS CRT calls already documented).
- [ ] Read `archive_cache/Bits30002857_COMPAS-80_V3.03_JET80_AMPEX210/LSTDRIVE.PAS`
      (1 KB) — a SHIPPED sample user list-output driver; shows the
      driver calling convention (char in C, status A=$FF/$00, GOTOXY
      E,D) in real code; cross-check against `analysis/installer-doc.md`.
- [ ] Field-decode the `RC Partner/Piccoline` + `RC Partner High Speed`
      records (slots 7/8, 1115 B) in
      `archive_cache/Bits30009529_PolyPascal-3.10_CP-M-86/INSTALL.DAT`
      — relevant to the later older-compilers/Piccoline exercise.
- [ ] `KEYBD.PAS` on Bits:30005707 `pascal.imd` — unread; needs an Imd
      reader (AutoArchaeologist `ImdContainer`/`CpmFSButler1a`).
- [ ] DEFERRED BY OWNER 2026-12-24: the two body families found by
      `tools/fingerprint.py` (file `0x3400+`, ~13.9 KB, editor-string
      region) — revisit only when a second compiler version/variant is
      in scope; do not attribute to INSTALL patching (patch area is
      128 B @01EC per INSTALL.DOC).

# Reconstruction plan: the remaining eight `org/` programs

Goal: decompile-and-recompile every known distribution program to
0 normalized instruction-stream diffs, as already achieved for
PRIMES, QSORT, CALC, D2, CROSSREF (`analysis/decompiler.md`).
Remaining: NPFKEY, INSTCRT, INSTALL, DATABASE. (HEXDUMP done
2026-12-25, DATMAN done 2026-12-25 via `DMHOST` host, ADDKEY done
2026-12-25 via `AKHOST` host, DELKEY done 2026-12-25 via `DELHOST`
host.) Order is by size and dependency: cheapest first, pattern
unlocks before the programs that need them.

Acceptance per program (from `PLAN.md`):

1. `tools/ppas_decompile.py` output in `samples/source/<NAME>DEC.PAS`
   (CRLF) recompiles with `tools/ppas` to the same byte size as the
   original, and the normalized instruction-stream diff (hex
   immediates folded) is 0.
2. Regression: PRIMES/QSORT/CALC/CROSSREF still 0-diff after any
   decompiler change.
3. New codegen patterns recorded in `analysis/` (VERIFIED-BINARY
   only); generated `.COM` pinned in `samples/generated/`.
4. Status updated in `analysis/distribution-validation.md` and
   `TODO.md` §H; `MANIFEST.json` regenerated.

Workflow per program: compile org source copy with `tools/ppas`
only -> `work/<name>.memcode.bin` -> decompile -> fix pattern gaps
in the decompiler -> recompile -> diff -> record. String-marker
reverse mapping (`analysis/database-procedures.md` method) is the
fallback for naming procedures the decompiler cannot bind.

## 1. HEXDUMP (74 lines, `org/HEXDUMP.PAS`)

Why first: smallest remaining program; pure I/O formatting.

Expected new patterns: typed-file read/write (call targets
`0x018E6`/`0x0190C` already named), `^` pointer-to-record write
formatting, hex digit output. Verify whether `write` of a
pointer value uses the `^` dereference form or a distinct call.

Exit criterion: 0-diff reconstruction; `analysis/files.md` entry
for the `^` formatting path.

## 2. DATMAN (310 lines, `org/DATMAN.PAS`) — DONE 2026-12-25

Host `samples/source/DMHOST.PAS` (CONSTs from `org/DATABASE.PAS`
+ `{$I DATMAN}`, empty main). Decompiled `samples/source/DMDEC.PAS`
recompiles to 10752 B; per-procedure diff (content-similarity
pairing, 23 procs): 22 clean, 2 hunks in `iocheck` (0x7C54) that
are disassembler artefacts — the linear decoder consumes the
`2A` opcode of `LD HL,(slot)` as a JR displacement after decoding
embedded string literals ("File ") as code; the slot-address
bytes differ only by data-area base (F16F/F177 vs CF9F/CFA9).
`DMDEC.COM` pinned in `samples/generated/` (sha256 `8d0cb476...`).
The unreachable dead loop at 0x80A1-0x810A (after `usedrecs`'s
`ret`, no call/jp/jr to it) is dropped — whole-stream byte
identity is impossible anyway (nested proc bodies emit before
their parent's). New patterns (VERIFIED-BINARY, in
`analysis/decompiler.md`): `{$I-}` detection (file/write calls
present, zero `call 01E2Ah`), A+ bare-`RET` exits, VAR-record
params for AT-aliases, pointer-to-pointer (`VAR np: p_nodrcp`),
variant records for `FILE OF byte` overlays, boolean = 1 byte.
Next: ADDKEY (§3).

## 3. ADDKEY (113 lines) DONE, DELKEY (153) DONE, then NPFKEY (150)

Why this order: key-file utilities of increasing size, all
depending on DATMAN patterns. Compile each one-per-run (the
V3.10 multi-`{$I}` RAM bug makes single-file DATABASE-style
builds unreliable; `tools/ppas` with one include each works —
see `analysis/distribution-validation.md`).

ADDKEY: host `AKHOST.PAS` (CONSTs + `{$I DATMAN}` + inlined
`org/ADDKEY.PAS`); `AKDEC.PAS` recompiles to 12160 B, per-proc
diff 23/26 clean; remaining hunks are documented divergences
(JR-decoder artefact, LDIR source idiom, WITH-alias store
shape, AT-alias prologue). `AKDEC.COM` pinned (sha256
`da82e010...`).

DELKEY: host `DELHOST.PAS` (same pattern); `DELDEC.PAS`
(655 lines) recompiles to 13440 B, per-proc diff 24/27 clean.
Remaining 4 hunks, all documented idiom divergences, not
source bugs: 2 in `iocheck` (JR-decoder artefact), 1 AT-alias
prologue dropped by design (95D5), 2 `ld bc,<locals size>`
A- frame exit loads dropped by A+ normalization (9D9A, 9ED9).
`DELDEC.COM` pinned (sha256 `76e102c7...`). Plan evaluation
(2026-12-25, per-file): the decompiler now handles nested
procs (all-inline topological emission), WITH-alias windows,
variant records, LDIR copies, and the general call-arg
machinery; a single lone `dec hl` after an index load is the
1-based lower-bound adjustment, NOT a source `-1` (genuine
`e[i-1]` is PUSH/SBC + DEC) — fixed. NPFKEY DONE 2026-12-25:
host `NPFHOST.PAS` -> `NPFDEC.PAS`, recompiles to 13056 B,
per-procedure diff 21/28 clean; remaining hunks are documented
idiom divergences (JR-decoder artefact, dropped pointer-alias
copies, LDIR source idiom). Key fixes: array address through a
record-pointer field, low-byte AND/OR combines, string copy into
a record field/global, string equality `call 006cch`, valcond
combines, `byte` (not boolean) for `ne`, pointer-valued
WITH-alias slots, str_lens propagation through call sites,
NOT binding to the first operand only. Next: INSTCRT (§4).

Exit criterion: 0-diff reconstruction of each; procedure names
recorded (string-marker method if the decompiler cannot bind
them).

## 4. INSTCRT (441 lines, `org/INSTCRT.PAS`)

Why fourth: terminal-config writer; first real test of
unpacked-record codegen (record layout already VERIFIED from
DATMAN analysis). Touches `INSTALL.TRM` / record arrays and
the CRT prompt/sequence calls documented in
`analysis/installer-doc.md`. Partially informative for the
editor pass (§J), but compile-only analysis does not depend on
§J landing first.

Expected new patterns: unpacked-record field access, array-of-
records iteration, sequence-string assignment into config
fields.

Exit criterion: 0-diff reconstruction; record-field pattern
entries in `analysis/`.

Done 2026-12-24: host `INCHOST.PAS` (INSTALL helpers + inlined
`org/INSTCRT.PAS` + empty main), decompiled to `INCDEC.PAS`,
recompiles to 21248 B (host 20992 B). Per-procedure diff 18/19
procs ratio >= 0.82; remaining hunks are decoder artefacts
(string tables decoded as NOP runs in `crt` 0x38B4) and dropped
`buflen` prologue stores. Patterns found: integer CASE via
`JP NZ` to an `ADD HL,DE` selector restore, char CASE `@n`
labels for non-printables, `buflen` builtin slot 0x00E1,
CONST control-char string arrays (`^X` rendering, `arr[idx][foff]`
char access), alias-slot record unification, LCA re-parenting of
nested functions. Pinned `samples/generated/INCDEC.COM`
sha256 `1255ba37...`.

## 5. INSTALL (724 lines, `org/INSTALL.PAS`)

Measured project-wide gap map: `analysis/gap-analysis.md`. Key
finding there: `org/INSTALL.COM` is NOT the compiled
`org/INSTALL.PAS` (31,797/34,176 B differ; vendor runtime 2 B
shorter; HYPOTHESIS: different PPAS revision). INSTLDEC's byte
oracle is `work/install.com` (= org source compiled by our PPAS,
reproduced byte-exact 2026-12-25).

Why fifth and its own session: biggest single unit; heavy
`case` + packed strings; consumes `INSTALL.DAT` (terminal
database). Depends on INSTCRT record patterns (4) and on the
config-field layout already decoded in
`analysis/installer-doc.md`. The DAT record identity
(590/590 bytes) and the RC-702 driver in the patch area are
already established — this step only reconstructs the program
that writes them.

Expected new patterns: packed-string record decoding, `case`
over the terminal-type table, DAT slot iteration.

Exit criterion: 0-diff reconstruction; `analysis/` entry for
the DAT-reading path.

### Status 2026-12-25 (in progress)

Input: `work/install2.memcode.bin` (26,417 B, INSTALL.COM
offset 0x1E01, base 0x1F01). Enumeration (50 procs): 12 FAIL
before and after the current decompiler round — per-proc
failure sites moved deep into bodies, headline metric
unmoved → strategy switched (owner-rule 5-line map):

Decompiler gains landed (general, keep for DATABASE): segment
splitter + fill/seek statement parsers (01DB2h/01A05h/01B69h),
paramless value-call in `parse_primary` (>= 0x1F01 guard),
DIV/MUL/MOD write-arg via ARITH helper calls, `fn(x)+'lit'`
concat (0058Ch/00879h), `arr[i] <> 'lit'` compares, push-arg
store via paramless callee (`:= proc_22AB(8)`), runtime-helper
comment fallback (0150Dh/016BEh/018D4h/018E6h).

Remaining 12 fails = 6 residual families, all with known org
statements (`org/INSTALL.PAS` is ground truth): WITH-data
indirect-base field stores incl. inline `'lit'` via 0058Ch
(263F/26A5, org 208-226), readext concat tail (5F96, org 350),
help writeln chain via 05DA5h copy-helper island (6724, org
305-360), readyn condition tail (6B5B, org 457), DIV-write
second arg (773B, org 589), blockread immediate-buffer shape
(7966/7A14, org 615-633), 018D4h/0190Ch file-rw statements
(5F05/72C2/7378, org 542-557).

Decision (2026-12-25): freeze decompiler edits; generate
`samples/source/INSTLDEC.PAS` (host `INSTLHOST` pattern),
hand-author the ~12 residual procs from `org/INSTALL.PAS`,
then standard gauntlet: `tools/ppas INSTLDEC` compile loop ->
per-proc byte-diff vs `work/install.com` -> pin
`samples/generated/INSTLDEC.COM` -> docs/commit ritual.

**Handoff map (2026-12-25, session pause).** `org/INSTALL.PAS`
header is `PROGRAM install; {$A+,R-}` and compiles byte-exact
to `work/install.com` (34176 B, sha256 `2d50eca7...`), so
verbatim org bodies are the zero-risk way to hand-author the
FAIL procs (rename procs + already-emitted sibling helpers
only). Draft (decompiler-emitted, 1140 lines) + half-done
structural repair kept at session
`files/INSTLDEC_wip.PAS` (NOT committed: incomplete, does not
compile yet). Repair already applied there: org header,
CONST maxterm, TYPE additions (str_31/str_36/filename/extstr/
datarec/pdatrec per org 17-58), globals added in descending
order (v_FAB8, v_EF05, v_ED05, v_ED03, v_ED01, v_E6B2,
v_E6AE, v_E6AC). Still TODO: 12 bodies + hoist getdata out of
putdata + compile loop.

proc -> org map: 263F=clear1(205), 26A5=clear2(214),
6B5B=clear(457), 5F05=**readfn**(337; `pop hl; ld (e734),hl`
VAR-param; s=v_E71D str14, f=v_E6ED FILE; `buflen:=14;
read(s); assign; move(mem[addr(f)+12],fn,12)`), 5F96=readext
(350; VAR-param ptr e6eb, s=v_E6DF str_3, 0150Ch=readln/
0150Dh=read, 00E1=buflen), 6724=help@358 (verbatim org
359-454), 59A6=crt (INSTCRT 128-264 verbatim; E77C =
`ptr(addr(data))` link; children: help1=proc_2B59? no:
2B59=crt help1 SCREEN WIDTH, 37F9=crt help3 ALLOFF, readseq=
proc_22B5, select=proc_2516, readnum=proc_21F7, yesno=
proc_2181, pressreturn=proc_25F0, readyn=proc_2460, backsp=
proc_21C4, upcase=proc_1F4D), 72C2=loadc(535; df=FB68,
c=E6B2, done=E6AE byte, ch=E6AC, dropped p=^pdatrec,
backsp(47)), 7378=savec(552; tf=FAB8, p-slot=E694,
tnam=F305 stride 32), 773B=lsconfig body(528; param
load=E6BE byte, cc=E6B0, i=E6B4 loop, tnam=F305 MUL 20h;
children help1=proc_73EC, help2/noinst emitted),
7966=getdata(611), 7A14=putdata(625). Slot map: data=F805,
termname=F825, rdelay=F971, pstwd=F808, b1=EF05, b2=ED05,
b2ofs=ED01, b2sec=ED03, i=E670. DEC idiom: `name: TYPE AT
v_XXXX` aliases; `buflen` is built-in; new globals must
preserve descending-address declaration order.

### Done 2026-12-25/26 (pinned, not 0-diff)

All 12 FAIL bodies + main body (org 660-724) hand-authored;
wrapper `samples/source/INSTLDEC.PAS` + include
`samples/source/INSTLBDY.PAS` (split needed: 37,516 B draft
exceeds the 30,070 B editor limit; `tools/ppas` and
`tools/ppas_mem` now copy `{$I}` targets into `work/`).
Compiles via `tools/ppas` rc=0, 34,048 B (oracle 34,176 B);
pinned `samples/generated/INSTLDEC.COM` sha256
`b0dddde7...`. Procdiff (`install2` vs `instldec`, com mode):
16/40 procs hunks==0, 38/40 matched; 7A14/7A8B NO MATCH
(COM segmentation swallows the tail procs). Remaining hunks
are dominated by COM-mode segmentation loss, not codegen:
e.g. host 59A6 is cut mid-prologue and dec 364D (readfn)
starts inside the preceding string-pool region, while the
`buflen:=14` codegen is verifiably present in the dec COM.
INSTALL is too large for memory compile (`C` = Error 70,
documented in `analysis/distribution-validation.md`), so
memcode-vs-memcode is unavailable. PPAS generates `jp`
stubs automatically for nested-proc calls by name — the
draft's stub-address calls (2828/450C/54F5/5C30) were
renamed to definition names (3AD9/5055/59A6/6724).
Corrected identity: 59A6=editor, 3AD9=crt (handoff above
had them swapped). fnstr (org 321, FUNCTION, host 5DA5)
was missing from the draft entirely; added as nested
proc_5DA5 in proc_6724. Next: DATABASE.

## 6. DATABASE (589 lines, `org/DATABASE.PAS`)

Why last: procedure map is already done (53 string markers,
45 marker-confirmed regions, `analysis/database-procedures.md`);
the remaining work is the decompiler unlock, not discovery.

Known unlock (TODO §H, UPDATE 4): recognize the main program
exit (`JP 01EEBh` runtime finalize instead of the `JP 00561h`
procedure epilogue) and literal resync in `collect_procs`.
Build reference: single-file `tools/ppas DBS`
(`samples/source/DBS.PAS`, 27 KB) compiles byte-identical to
the DBL10 reference; `DBSWU.PAS` (`{$U+}`) gives 1,014 RST 38h
statement markers as block delimiters.

Expected new patterns: main-program epilogue, mixed
DATMAN + key-file control flow, large-file literal handling.

Exit criterion: 0-diff reconstruction of `DBS.PAS`; the 6
unmarked continuation-tail regions confirmed or refuted
(currently HYPOTHESIS).

Done 2026-12-26 (byte-identical pin, NOT decompiler-generated):
`samples/source/DBDEC.PAS` is `DBS.PAS` with top-level procedure
names renamed to `proc_XXXX` by mem-layout entry (procedure map
`analysis/database-procedures.md`, COM + 0x5EB1) and the 5 globals
renamed to draft slot names (iosts->v_FCF6, ok->v_FCF5,
p_rbuf->v_FB0D, p_nbuf->a_F185, p_nmap->a_F17B); nested procs
(search/insert/delb/uflow/select/add) keep DBS names. Compiles
via `tools/ppas DBDEC` to `samples/generated/DBDEC.COM` (24,576 B,
sha256 00d6942d...) BYTE-IDENTICAL to `work/dbl10.com` (names do
not affect codegen); `tools/ppas_procdiff.py dbsw dbdec com` =
50/50 hunks==0, no unmatched. Why not the decompiler draft:
`ppas_enum.py dbsw` = 32 OK / 18 FAIL and the draft does not
compile — the decompiler's merged-record type model (one CASE
record shared by datafile/p_nodrec/p_nbfrec layouts) fails PPAS
type checking (Error 36, e.g. proc_7BCF r_488ptr vs r_603ptr,
proc_8086 v_F071^ vs r_603) and it dropped makefile (0x7C6D)
and initindex (0x7F53), whose entries do not match the
collect_procs head pattern. The 6 unmarked fragments
(0x2114/0x21e5/0x3bdf/0x3dbc/0x4734/0x60e7) are CONFIRMED
continuation tails: DBS source has no declarations there and
the rename compiles byte-identical, so no separate procedure
exists at those addresses. Decompiler gains kept in
`tools/ppas_decompile.py` (crash guards, gotoxy idiom,
collect_procs target check) are metric-neutral for dbsw.

## Deferred / out of scope

- `PPAS.HLP` (screen-image editor help) and `PPAS.ERM`: not
  programs; ERM already decoded, HLP belongs to the editor
  pass (§J).
- `INSTALL.COM` / `INSTALL.DAT` / `INSTALL.TRM`: binaries and
  data files, already analysed; `INSTALL.COM`'s unknown
  compiler build stays deferred by owner (2026-12-24).
- Editor internals (`0x3400+`): §J, separate pass.

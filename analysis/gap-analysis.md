# Gap analysis — where the reconstruction stands vs. its goal (2026-12-25)

Purpose: an explicit, measured map of the distance between the current
repository state and the project goal, so "a good place to stop" is a
decision made against evidence rather than feel. Every number below is
either VERIFIED-BINARY (re-measured this session, commands given) or
labelled HYPOTHESIS / DOCUMENTED.

Goal definition (PROJECT.md): recover readable, byte-faithful Pascal
sources for the PolyPascal-80 V3.10 distribution — every `org/` program
re-expressed as a `.PAS` whose PPAS compile reproduces the vendor
binary, plus understanding of the compiler/runtime prefix.

---

## 1. Per-program ledger

"Clean" = per-proc strict metric: instruction-stream hunks == 0
(`tools/ppas_procdiff.py`, host = CONSTs+{$I}+inlined org body vs DEC
build). All pins recompiled fresh 2026-12-25 and verified byte-identical
to `samples/generated/*.COM` (sha256 match; INCDEC `1255ba37…` confirmed).

| Program | Source state | Artifact pin | Residual gap (measured) |
|---|---|---|---|
| PRIMES.PAS | verbatim org | — | none (not compiled; specimen only) |
| SORT/QSORT | org source | — | §C corpus 36/36 done; QSORT never byte-compared (DOCUMENTED as "untested") |
| DATMAN | `DMDEC.PAS` done | `DMDEC.COM` | strict clean **20/23** procs; recorded metric 22/23 ("clean" earlier counted decoder-artifact hunks as pass — metric-definition gap, see §5) |
| ADDKEY | `AKDEC.PAS` done | `AKDEC.COM` | strict clean **20/26**; residual hunks documented idiom divergences (JR-decoder artefact, LDIR source idiom, WITH-alias store) |
| DELKEY | `DELDEC.PAS` done | `DELDEC.COM` | strict clean **21/27**; CLAUDE.md claimed 24/27 (wrong, fixed this commit) |
| NPFKEY | `NPFDEC.PAS` done | `NPFDEC.COM` | strict clean **22/28**; hunks: JR artefact, dropped pointer-alias copies, LDIR idiom |
| INSTCRT | `INCDEC.PAS` done | `INCDEC.COM` | disk-compile mode (memory-compile impossible, §4); 10/19 strict clean under com-mode normalisation, recorded ratio metric 18/19 ≥ 0.82 |
| INSTALL | **partial** — decompiler draft + structural repair done, 12 bodies unwritten | — | 12 FAIL procs (decompiler limits A–K); WIP at session `files/INSTLDEC_wip.PAS`; oracle question resolved in §3 |
| DATABASE | not started | — | unlock items known: main-program exit `JP 01EEBh`, literal resync in `collect_procs`; reference `samples/source/DBS.PAS` |
| (editor) | deferred | — | §J by owner decision; `PPAS.HLP` belongs to that pass |

Compiler-side deliverables DONE: runtime routine table with 13 exact
identities (incl. `0150Dh` = `read` vs `0150Ch` = `readln`), 53-entry
runtime map, ABI, prefix boundary VERIFIED-BINARY (EOFR `0x1F01`),
fingerprinting (`tools/fingerprint.py`, known builds JSON), 126-char
line cap (VERIFIED runtime: col-127 Error 52), DEC idiom rules
(PROJECT.md gotchas).

## 2. The decompiler gap (measured)

`tools/ppas_decompile.py` (state frozen 2026-12-25, anti-loop rule):
on `install2` memcode it resolves **30 OK / 12 FAIL** of 50 collected
procedures (`tools/ppas_enum.py`; traceback per proc via
`tools/ppas_trace.py`, disasm via `tools/ppas_dump.py`).

The 12 FAIL classes and their root causes (A–K) are enumerated with
addresses in `analysis/reconstruction-plan.md` §5; they are all
decompiler-limitation classes, not unknown semantics — every one has a
known org source to hand-author from. Known artefact classes that
generate non-blocking diff hunks (documented, accepted precedent):
JR-relative decoder, embedded string literals breaking the linear
decoder (12360 spurious procs on INSTALL), `buflen` prologue stores,
dropped pointer-alias copies, LDIR/AT-alias idioms, A- frame exit
`ld bc` loads.

## 3. INSTALL.COM: the vendor binary is NOT this compiler's output

VERIFIED-BINARY (2026-12-25):

- `samples/source/INSTALL.PAS` == `org/INSTALL.PAS` (cmp); fresh
  `tools/ppas INSTALL` reproduces `work/install.com` exactly
  (sha256 `2d50eca7…`, 34176 B) — same as the Dec-23 build.
- `work/install2.memcode.bin` == `work/install.com[0x1E01:]` (cmp).
- `org/INSTALL.COM` (sha256 `ba505006…`, 34176 B) vs that compiled
  image: **31,797 / 34,176 bytes differ** (93%). Region breakdown:
  TPA entry table 104/256, runtime prefix [0x100,0x1E01) 5944/7425,
  first 4 KiB of code 763/768, remainder 24986/25727. Only 303 bytes
  are equal in both.
- Entry jump: compiled `C3 FF 1E` (JP 1EFFh) vs vendor `C3 01 1F`
  (JP 1F01h) — the vendor's runtime prefix is **2 bytes shorter**;
  program string offsets are uniformly −2 (e.g. "ALLOFF SEQUENCE"
  0x3990 vs 0x3992, "SCREEN WIDTH" 0x2AD4 vs 0x2AD6).
- Compiled prefix == `PPAS.COM` prefix (VERIFIED earlier); **vendor
  prefix != `PPAS.COM` prefix** (7378 of 7425 bytes differ). Same
  strings with same multiplicities (ALLOFF/Regnecentralen/Clear
  configuration 3×/3×/1× in both) → same program family, different
  build. No XOR/encoding transform (303 both-zero bytes rule that
  out).
- `analysis/fingerprinting.md` had already logged `INSTALL.COM` as a
  distinct unknown build `f7e6fb261` (pstwd=0, "unconfigured copy");
  `reconstruction-plan.md` Deferred notes it was left out by owner
  decision 2026-12-24. This section quantifies that deferred item.

HYPOTHESIS (unconfirmed): the shipped `INSTALL.COM` was built with a
different PPAS compiler revision (its runtime is 2 bytes shorter and
its prefix differs everywhere from the shipped `PPAS.COM`). A DBM/C
memory-compile path is ruled out as the explanation (reproduced
identical to disk compile).

Consequence for reconstruction: **INSTLDEC's byte-diff oracle is
`work/install.com`** (org source compiled by our PPAS), exactly like
the five DEC programs. The vendor `INSTALL.COM` is a second,
unreproduced artifact; closing that gap would need a candidate
compiler build (archive hunt) and is NOT on the critical path.

## 4. Build-environment constraints (VERIFIED this session)

- Memory compile (`L C M Q`) of the large INSTALL-family sources
  fails when `work/PPAS.ERM` (2432 B) is on the emulated disk:
  Error 70 for DELDEC/hosts; move ERM aside and restore after
  (already documented in `distribution-validation.md`).
- INCDEC (and by extension INSTALL) cannot memory-compile at all
  (Error 69, line number drifts between runs) even without ERM →
  disk compile (`P`) + `tools/ppas_procdiff.py … com` mode.
- `tools/ppas_mem` mis-extracts when `mem.log` has duplicate `Code:`
  lines (INCHOST case): take the **last** match (pattern in
  `analysis/gap-analysis` authors' note — see `tools/ppas_procdiff.py`
  docstring pointer).
- PPAS source lines cap at 126 chars (VERIFIED runtime); decompiler
  drafts of write-heavy procs need manual pre-wrapping.

## 5. Metric-definition gap (documented for honesty)

Recorded per-proc counts (e.g. DATMAN "22/23 clean") were produced
before the strict hunks==0 definition existed; re-measured strict
numbers are lower (20/23 etc., table §1). Both are true statements
about different definitions. From 2026-12-25 the canonical metric is
`tools/ppas_procdiff.py` hunks==0; recorded historical numbers are
kept where they are historical claims.

## 6. Tooling availability gaps closed today

- `tools/ppas_enum.py`, `tools/ppas_trace.py`, `tools/ppas_dump.py`
  promoted from /tmp (verified on install2).
- `tools/ppas_procdiff.py` promoted from /tmp (verified on all five
  pairs; the TODO's own "if lost, recreate" risk is closed).
- Reference memcodes for host files were missing and regenerated
  (`work/{dmhost,akhost,delhost,npfhost,inchost}.memcode.bin`);
  inchost required manual extraction (duplicate `Code:` lines).

## 7. Remaining gaps, ranked by value

1. **INSTALL completion** (next action): 12 hand-authored verbatim-org
   bodies → compile loop → procdiff vs `work/install.com`. Everything
   needed is in `reconstruction-plan.md` §5 (proc→org map, slots,
   helper ids) + session WIP file.
2. **DATABASE** (last program): host pattern proven five times;
   unlock = main-exit `JP 01EEBh` + literal resync in `collect_procs`.
3. CALC/CROSSREF tails: instruction-identical status untested
   (DOCUMENTED "semantically complete only").
4. QSORT: §C compiles clean but never byte-compared against org.
5. Vendor `INSTALL.COM` build provenance (archive hunt; §3 HYPOTHESIS).
6. Editor §J, family exercise §I, real-CP/M testbed §G: owner-deferred.

## 8. Suggested stopping point

Stopping here is defensible: all five completed DECs reproduce their
pins byte-exactly from a clean checkout + docker; every gap above is
written down with its unlock condition; the harnesses to resume each
one are in `tools/`. The natural next resumption is §7 item 1 (INSTALL
bodies), which requires no new tooling.

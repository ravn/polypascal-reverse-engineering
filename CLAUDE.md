# Claude Code instructions — PolyPascal-80 (Z80 / CP/M-80)

Read `PROJECT.md` first, then `README.md`, `PROJECT_NOTES.md`,
`SOURCES.md`, and `TODO.md`. `AGENTS.md` is generic cross-project
working agreements (verified identical to canonical 2026-12-23) —
do not edit it locally.

## Current reality (supersedes earlier handoff claims)

- Real artefacts exist in `org/`: `PPAS.COM` (PolyPascal-80 V3.10,
  CP/M Standard Version, 1985), `PPAS.ERM` (Danish error messages),
  `PRIMES.PAS` (one source specimen). See `PROJECT.md` for hashes
  and byte-level facts. The old "no compiler or disk image has been
  inspected" claim is false.
- `org/PPAS.COM` is a **configured** copy (owner-confirmed).
  Compile procedure: `PPAS` → `L PROGRAM` → `P` → `Q`. The "unconfigured
  copy" string at `0x29A7` is a conditional message, not a state marker.
  **Provenance CONFIRMED 2026-12-24:** all 18 `org/` files match by
  SHA-256 the excavation listing of Bits:30003287 ("PolyPascal v. 3.10
  med eksempler for RC700") — see `SOURCES.md`. (The "no generated
  .COM / untested prefix" statements below are superseded: cpmemu
  environment is built, corpus TODO §C is 36/36, prefix boundary
  VERIFIED-BINARY, EOFR = 0x1F01.)
- `tools/compare_prefix.py` is implemented and validated on
  synthetic fixtures (`tools/test_compare_prefix.py`, 8 tests) AND
  run on real output (7,694-byte common prefix; PPAS.COM matches from
  offset 5 to `0x1E01` except bytes `0x03-0x04` = `pstwd` magic).
- Fingerprinting toolchain DONE (`tools/fingerprint.py`,
  `analysis/fingerprinting.md`, `analysis/fingerprints.json`); vendor
  install doc extracted to `analysis/installer-doc.md` from cached
  `INSTALL.DOC`. Research-agent report fully integrated into
  `analysis/datamuseum-corpus.md` §10 + `installer-doc.md`. Measured
  gap map + vendor-binary finding: `analysis/gap-analysis.md`
  (`org/INSTALL.COM` is NOT this compiler's output; INSTLDEC byte
  oracle = `work/install.com`; canonical per-proc metric =
  `tools/ppas_procdiff.py` hunks==0).

## Rules

- **Questions about reasoning/choices are not pushback**
  (owner fact 2026-12-25): the owner asks "why" to understand
  the background, not to challenge the decision. Answer plainly
  with the real grounds (including what was NOT evaluated);
  do not defend, over-justify, or re-litigate the choice.
- **All knowledge goes into git** (owner rule 2026-12-24): facts,
  gotchas, build traps, and method lessons are recorded in
  `PROJECT.md` (gotchas section), `CLAUDE.md`, `analysis/`, or
  `tools/` — never left only in chat, so other sessions/machines
  inherit them.
- **Run PPAS builds only via `tools/ppas`** — it pre-flights
  `tools/ppas_check` (CP/M 8.3 names incl. `{$I}` targets, CRLF-
  before-`^Z` EOF, ~30 KB editor limit) before paying the docker
  round-trip; see PROJECT.md "CP/M-80 build gotchas".
- **Anti-loop / progress receipt (owner rule 2026-12-25)**: one
  crash at a time is forbidden. Before fixing, enumerate ALL
  failure sites in one pass (all crash addresses, all compile
  errors via truncation bisect); use `org/` as ground truth for
  what the code should be; make one general fix per pattern, not
  one per crash site; regression-test the other specimens after
  each change and report the metric (procs 0-diff / error count)
  each iteration. If two consecutive iterations do not move the
  metric, STOP: write a 5-line map (current model, what was
  falsified, remaining candidates, where cost was burned, decision
  wanted) instead of continuing. A minimal repro that cannot
  reproduce the trigger after 3 probes means the model is wrong —
  say so and re-model, do not probe a fourth time.
- **Dig before probing (owner rule 2026-12-25)**: between
  attempts, re-read the exact bytes at the hunk in BOTH binaries
  and the `org/` source for that statement, and first verify the
  two source texts are actually different at the diverging
  statement. If the source texts are identical, the divergence is
  compiler idiom/register state, not decompiler output — do not
  probe source-shape variations; record it as a known divergence
  and move on. Every probe must name the single hypothesis it
  tests and the result that would falsify it; a probe that cannot
  falsify anything is not run. Six probes varying flags, record
  size, types, and nesting on the ADDKEY LDIR idiom all failed
  because the shapes were already identical — the cost was in
  probing before checking that.
- PolyPascal-80 / Z80 / CP/M-80 only. Do not conflate with
  PolyPascal-86/Piccoline (8086).
- Do not invent addresses, routine names, runtime lengths, or
  compiler behaviour. Label claims CONFIRMED-BY-OWNER,
  VERIFIED-BINARY, DOCUMENTED, HYPOTHESIS, or ILLUSTRATIVE.
- Preserve `org/` byte-for-byte; work on copies in `samples/`.
  (Owner-directed exception 2026-12-24: trailing `^Z` EOF padding
  stripped from all `org/*.PAS`; original hashes kept in git history
  and `PROJECT.md`.)
- Start from hashes, format identification, and byte comparisons;
  keep a minimal source specimen + binary for every inferred pattern.
- Prefer reproducible scripts and JSON reports. No premature
  decompiler work: establish runtime boundary, ABI, and instruction
  patterns first.
- Cache Datamuseum/BitArchive artifacts in `archive_cache/` with source
  URL + sha256 provenance (owner, 2026-12-24); search `archive_cache/`
  and `hashes/` before any re-download.
- Original identifiers/comments/formatting are generally
  unrecoverable; target semantic reconstruction with confidence
  annotations.

## Ghidra Function ID (DONE 2026-12-26)

Ghidra 12.2 now recognises PolyPascal-80 binaries: build + demo via
`tools/ghidra_fidb.sh [TARGET]` (fast: `--apply`). fidb = 221 runtime
functions from HEXDUMP+DMDEC (NOT PPAS.COM: overlays pollute the
library); apply on a vanilla import matches 10/86 stock-created
functions and labels them `Library: PolyPascal-80 V3.10 PPAS-80`
with vendor names. Verified traps (FID relabels existing functions
only; preScript registration; -process/-deleteProject semantics;
never inline multi-line scripts into `docker run bash -c`/heredoc)
are in `analysis/ghidra-notes.md` — read before touching
`ghidra_scripts/ppas80_*` or the driver. Apply keeps the analyzed
projects for GUI inspection; end-user walkthrough (Symbol Tree
`ppas_*` names, plate comment, Bookmarks category "Function ID
Analyzer") is `analysis/ghidra-fidb-guide.md`.

## RUNTIME.ASM workflow (retired 2026-12-30)

- `samples/source/RUNTIME.ASM`, `ppmath48*.asm`, `tools/pasmo.Dockerfile`,
  and `tools/verify_runtime.sh` (`pasmo --alocal`) were retired on
  2026-12-30 (preserved in git history), superseded by
  `disasm/01_RUNTIME.ASM` + `sjasmplus` (`./tools/verify_ppas.sh`).
- Historical background and pasmo notes remain in `analysis/runtime-asm.md`.

## PPAS.COM disassembly (`disasm/`, active 2026-12-28)

- Complete modular disassembly of `org/PPAS.COM` (`28,416` bytes,
  `0100H..6FFFH`) across `disasm/PPAS.ASM`, `PPAS_EQU.INC`, and
  `01_RUNTIME.ASM`..`10_WORKRAM.ASM`, organized into `MODULE`s
  (`CFG`, `MONITOR`, `EDITOR`, `COMPILER`) with `0` generic local
  labels and `ASSERT`ed module boundaries.
- Assembled with **`sjasmplus`** (`USE_LUA=0`): uses native
  `tools/mac/sjasmplus` (gitignored macOS arm64 binary) if present,
  else `PATH`, else Docker `sjasmplus:latest`
  (`tools/sjasmplus.Dockerfile`).
- Hard gate = `./tools/verify_ppas.sh` (`0 errors, 0 warnings`,
  `IDENTICAL (28416 bytes)` against both `org/PPAS.COM` and
  `PPAS_30003066_e72cf7502.COM` via `IFDEF FIX_SCROLL_STATUS`).
- Deep-dive architecture notes: `analysis/random-generator.md`,
  `analysis/editor-architecture.md`, `analysis/compiler-codegen.md`,
  `analysis/compas-polypascal-family.md`.

## Next task

Fresh machine: follow `PROJECT.md` "Starting on a fresh machine"
(venv, Docker images, Ghidra 12.2 zip, oracle regeneration, smoke
test) — all state needed to resume lives in git; `work/` is
regenerable. Reconstruction plan (`analysis/reconstruction-plan.md`)
is the active task: DATMAN done 2026-12-25 via `DMHOST` host (`samples/source/DMDEC.PAS`
-> `samples/generated/DMDEC.COM`, 22/23 procs clean, 2 hunks are
decoder artefacts from embedded string literals). ADDKEY done
2026-12-25 via `AKHOST` host (`samples/source/AKDEC.PAS` ->
`samples/generated/AKDEC.COM`, 23/26 procs clean, remaining hunks
semantically identical: JR-decoder artefact, LDIR source idiom,
WITH-alias store shape). DELKEY done 2026-12-25 via `DELHOST`
host (`samples/source/DELDEC.PAS` -> `samples/generated/DELDEC.COM`,
13440 B; strict hunks==0 metric 21/27 per
`tools/ppas_procdiff.py` — the earlier "24/27" used a looser
definition, see `analysis/gap-analysis.md` s5; remaining hunks:
JR-decoder artefact, AT-alias prologue, 2x A- frame `ld bc` exit
loads — all documented idiom divergences). NPFKEY done 2026-12-25 via `NPFHOST` host
(`samples/source/NPFDEC.PAS` -> `samples/generated/NPFDEC.COM`,
13056 B, 21/28 procs clean; remaining hunks: JR-decoder artefact,
dropped pointer-alias copies, LDIR source idiom). INSTCRT done
2026-12-24 via `INCHOST` host (INSTALL helpers + inlined
`org/INSTCRT.PAS`): `samples/source/INCDEC.PAS` ->
`samples/generated/INCDEC.COM`, 21248 B, per-proc diff 18/19
>= 0.82. INSTALL done 2026-12-26 (pinned, not 0-diff):
`INSTLDEC.PAS` wrapper + `INSTLBDY.PAS` include (all 12 FAIL
bodies + main body hand-authored verbatim from `org/`), compiles
34,048 B vs oracle 34,176 B, procdiff 16/40 hunks==0 (rest
dominated by COM-mode segmentation loss; INSTALL is too large
for memory compile, `C` = Error 70). See
`analysis/reconstruction-plan.md` s5 "Done 2026-12-25/26".
DATABASE done 2026-12-26 (byte-identical pin): `DBDEC.PAS`
= `DBS.PAS` renamed to proc_XXXX/slot names, compiles to
`samples/generated/DBDEC.COM` (24,576 B) byte-identical to
`work/dbl10.com`, procdiff dbsw 50/50 hunks==0; the decompiler
draft was unusable (merged-record type model, Error 36) and
the 6 unmarked fragments are confirmed continuation tails.
See `analysis/reconstruction-plan.md` s6. Next: no active
reconstruction target — editor reconnaissance (§J) and the
body-family question remain deferred by owner. CP/M environment + prefix comparison +
fingerprinting + vendor install doc are DONE (see PROJECT.md,
analysis/installer-doc.md, analysis/fingerprinting.md).
Use `tools/fingerprint.py` on any new binary before analysing it
(known builds in `analysis/fingerprints.json`).

2027-01-02 session (Thorbjørn):
- README omskrevet til disassemblerings-præsentation med moduloversigt,
  memory layout (editor + compiler), ABI, overlay-mekanisme, tp3-decompiler.
- `PROJECT.md` "Starting on a fresh machine" trin 4: sjasmplus byg-fra-kilde.
- GitHub-repo omdøbt til `polypascal80-reverse-engineered`.
- `archive_cache/Bits30005686_LK-stat_v1.00_Piccolo.imd` tilføjet og
  verificeret: piccolo270 diskdef (`skew 2, boottrk 4`) i cpmtools;
  LK-STAT.COM er PolyPascal-80 V3.10 fix0 med 2 overlay-filer.
- tp3-decompiler: overlay round-trip virker (`rt2.py` loader .000/.001
  automatisk); 3 bugs rettet (Error 80/37/43); `test_ppas_charfields.py`
  tilføjet; `test_all.py` 22/22. Se PROJECT.md gotchas for detaljer.

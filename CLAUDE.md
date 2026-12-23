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
  Compile procedure: `PPAS` → `L PROGRAM` → `P` → `Q`. No
  generated `.COM` exists yet (no CP/M-80 environment has run it),
  so the byte-identical runtime-prefix claim (owner report only)
  is still **untested**. The "unconfigured copy" string at
  `0x29A7` is a conditional message, not a state marker.
- `tools/compare_prefix.py` is implemented and validated on
  synthetic fixtures (`tools/test_compare_prefix.py`, 8 tests).
  Not yet run on real generated output.

## Rules

- PolyPascal-80 / Z80 / CP/M-80 only. Do not conflate with
  PolyPascal-86/Piccoline (8086).
- Do not invent addresses, routine names, runtime lengths, or
  compiler behaviour. Label claims CONFIRMED-BY-OWNER,
  VERIFIED-BINARY, DOCUMENTED, HYPOTHESIS, or ILLUSTRATIVE.
- Preserve `org/` byte-for-byte; work on copies in `samples/`.
- Start from hashes, format identification, and byte comparisons;
  keep a minimal source specimen + binary for every inferred pattern.
- Prefer reproducible scripts and JSON reports. No premature
  decompiler work: establish runtime boundary, ABI, and instruction
  patterns first.
- Original identifiers/comments/formatting are generally
  unrecoverable; target semantic reconstruction with confidence
  annotations.

## Next task

Acquire/configure a runnable PPAS and a CP/M-80 environment, record
`org/` provenance in `SOURCES.md`, generate >=3 `.COM` specimens,
then run `tools/compare_prefix.py` against real output.

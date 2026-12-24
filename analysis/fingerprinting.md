# Compiler fingerprinting — identifying a random PPAS-family binary

Owner directive (2026-12-24, CONFIRMED-BY-OWNER): "du kan måske bruge
fingeraftryk på installationen til at deducere compilerversionen senere
når vi har en tilfældig binær" — use install fingerprints to infer the
compiler version of an arbitrary binary later. This is that tool.

Tool: `tools/fingerprint.py` (stdlib only). Known-build DB:
`analysis/fingerprints.json` (regenerate: `python3 tools/fingerprint.py
--update-db <files>`).

## What identifies what (VERIFIED-BINARY, 6-file corpus)

| Feature | File bytes | Tells you |
|---|---|---|
| `build_id` | sha256 of `[0,0x1E01)` with bytes 3-4 and the config head `[32,364)` zeroed | runtime lineage (shared by compiler + everything it compiles) |
| `body_id` | sha256 of `[0x1E01,end)` with the 312-B tail config window (`edofs+3−256`) zeroed | which compiler body produced it (meaningful for PPAS copies only) |
| config head | 32..363 | terminal installation (termname, geometry, escape sequences) |
| DAT match | head[32:364] + splice + tail[258] vs each `INSTALL.DAT` record | exact database slot used at install time |
| `pstwd` bytes 3-4 | `$9090` = installer-configured (the compiler itself); `$0000` = compiled program | file classification |
| version strings | regex `PolyPascal.{0,12}?N.N` in first 0x2100 B | advertised version (all corpus copies: `V3.10`) |

The DAT-record splice (VERIFIED this session): an INSTALL.DAT record
(590 B) is NOT a copy of the COM's two blocks side by side — it is
`head-part termname..f3 (332 B)` immediately followed by `tail-part
rdelay+altkey (258 B)`. `org/PPAS.COM` matches DAT record 3 across all
590/590 bytes with that splice (upgrades the earlier "22 fields" claim;
the earlier `parse_install` head-sequence dump read `~Y;`-style values
from the wrong window — the true RC-702/703 head sequences are
`gxyls=06, clhs=0C, cess=1F, cels=1E, ilns=01, dlns=02`, byte-identical
to DAT slot 3).

## Corpus results (2026-12-24)

| Copy | Bits | build_id | body_id | terminal (DAT slot) |
|---|---|---|---|---|
| `org/PPAS.COM` | ours | `27bf5fa83` | `f95b292b7` | RC-702/703 (3) |
| `PPAS_30005922_7d4890f57.COM` | RC700 | `27bf5fa83` | `f95b292b7` | RC-702/703 (3), colblin=0 |
| `PPAS_30003066_e72cf7502.COM` | Piccolo | `27bf5fa83` | `ba33aae40` | RC-702/703 (3) |
| `PPAS_30004325_662d86116.COM` | Butler | `27bf5fa83` | `ba33aae40` | 'Butler' (none — custom) |
| `PPAS_30002863_29b528571.COM` | JET80 | `27bf5fa83` | `ba33aae40` | 'AMPEX 210 (emulering: A210)' (none — custom) |
| `work/program.com` | compiled here | `27bf5fa83` | (its own) | RC-702/703 (3), pstwd=0 |
| `org/INSTALL.COM` | shipped installer | `f7e6fb261` | (its own) | 'IBM PC with Baby Blue II' (16), pstwd=0 |

`org/INSTALL.COM` is itself PPAS-family (entry `C3 FF 1E`, valid
config head) — but its `build_id` differs from our `PPAS.COM` and its
inherited config head matches **DAT slot 16**, not slot 3.
VERIFIED-BINARY: the shipped installer was compiled by a *different*
PPAS installation (a machine configured for an IBM PC with Baby Blue II
card, and a compiler build whose runtime prefix we do not have cached).
Its `edofs` (`0x1EFF`) also differs from our runtime's (`0x1F01`) —
different runtime layout. (HYPOTHESIS, not yet investigated: an
earlier PolyPascal/COMPAS-80 build — revisit when more builds are in
scope, owner deferral 2026-12-24.)

All five archive copies + our own compiler share runtime prefix hash
`27bf5fa83` and advertise `V3.10`. Files cached under
`archive_cache/ppas_variants/` with `PROVENANCE_ppas_variants.json`
(owner rule: archive artifacts live in the repo).

Key verified facts:

1. **RC700 copy vs `org/PPAS.COM`: 1 byte in the entire 28,416-B file**
   — file `0x55` = `colblin`, per `INSTALL.DOC` the **GOTOXY coordinate
   order** (0 = Y before X; mem `0155`): FF (ours) vs 00 (disk binary).
   Same build, different installed value. Note the archive disk's own
   PPAS.COM (00) disagrees with its own INSTALL.DAT slot 3 (FF) —
   someone hand-tweaked the disk binary (or loaded another DAT); which
   is HYPOTHESIS. (Corpus doc had claimed "offset 86"; actual is
   85/`0x55` — corrected in `datamuseum-corpus.md` §3.6.)
2. **Family split inside the same version**: body ids `f95b292b7`
   {ours, RC700} vs `ba33aae40` {Piccolo, Butler, JET80}; the ~13.9 KB
   difference is concentrated at file `0x3400..0x6FFF` (RAM
   `0x3500..0x70FF`), which contains the editor's prompt strings
   ('Help file not found', 'No block is marked', 'Read which file?').
   Nature UNINVESTIGATED — owner (2026-12-24): only one compiler in
   scope so far, the family question "comes down the road" (deferred;
   queued in TODO.md). Do not chase now.
3. Butler and JET80 copies carry terminals NOT in the shipped
   INSTALL.DAT (custom installations) — evidence the installer accepted
   user-defined profiles beyond the 17 database entries (consistent
   with `lsconfig`'s edit mode).
4. Compiled programs inherit the whole config head verbatim (only
   `pstwd` zeroed) — so a random .COM's `termname` names the terminal
   its compiler was installed for.

## Usage on a random binary

```
python3 tools/fingerprint.py mystery.COM
```

Exit 2 + "NOT PPAS-family" if bytes 0-2 aren't `C3 lo hi`, `edofs` is
outside `0x100..0x3000`, or the termname length byte is corrupt.
`--json` for machine-readable output. Compare `build_id`/`body_id`
against `analysis/fingerprints.json`; an unknown id = a compiler build
not yet in the corpus (fetch a candidate disk, re-run `--update-db`).

## Limitations / honest unknowns

- `build_id` covers only the 0x1E01-byte runtime prefix — every V3.10
  copy seen so far shares it, so version discrimination between close
  builds may need `body_id` (which is why both are recorded).
- `body_id` on compiled programs is per-program (their own code), not a
  compiler identifier.
- `unconfigured_marker` only means the literal string exists; compiled
  programs that link the CRT unit carry it too (org/INSTALL.COM: True).
  Trust it only for configured-PPAS classification together with
  `pstwd`.
- No copy in the corpus has yet been matched against an older compiler
  version (pre-3.10) — the "version inference" use case is untested
  until a second version appears (TODO §I differential-corpus work).
- The 0x3400+ family divergence (editor zone) is unexplained; do not
  attribute it to INSTALL patching (the documented user patch area is
  only 128 B at mem `01EC`..`026B` per `INSTALL.DOC`, and both
  families' patch areas match their own DAT data).

## Tool gotchas (bugs found and fixed 2026-12-24 — do not regress)

- `struct` for the head record: little-endian `"<BH"` for
  `(f1, edofs, pstwd)` — `"<HB"` silently misparses `edofs`.
- Sanity bound on `edofs` must allow values up to `0x3000`; legit
  PPAS.COM has `0x1F01` (rejecting `>= 0x1F01` rejects everything).
- `build_id` must zero bytes 3-4 (`pstwd`) AND the config head
  `[32,364)`; otherwise every installed copy gets its own build id.
- DAT slot match requires the head+tail SPLICE
  (`data[32:364] + data[edofs+3-256 : edofs+3+2]`), not a contiguous
  590-B read; `body_id` must zero the same 312-B tail.
- `STR8_FIELDS` need per-field widths — str4 fields (`gxyss`, `gxyts`)
  are 5 B not 9 B; wrong widths shift all later offsets by 8.
- Version regex must be `rb"PolyPascal.{0,12}?(\d+\.\d+)"` with
  `re.S`: "PolyPascal-80 V3.10" breaks a naïve char-class version.
- After any semantic change to the ids, `rm analysis/fingerprints.json`
  and rebuild from scratch — `--update-db` merges and leaves stale
  `seen_in` entries behind.

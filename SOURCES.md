# Sources and provenance

This file distinguishes source leads from files actually inspected.

## Full corpus survey (2026-12-24)

- Larger PolyPascal-80 programs, disk provenance, download recipe,
  rejected false positives, and negative web-search results:
  **`analysis/datamuseum-corpus.md`** (start there for any "what else
  exists" question).

## User-provided archive lead

- Datamuseum record supplied by project owner:
  https://datamuseum.dk/aa/rc700/2b/2ba946bad.html
- Description from conversation: original distribution diskette relevant to PolyPascal-80.
- RESOLVED 2026-12-24: this Piccolo disk is a different build; `org/` actually
  comes from Bits:30003287 (see below).
- The owner has specifically clarified that the target is CP/M-80 / Z80, not the Piccoline 8086 edition.

## Related archive lead mentioned during discussion

- RC702 disks archive / PolyPascal v3.10 lead:
  https://rc700.dk/rc702-disks/
- Treat as an alternate lead only. Verify disk contents, version, CPU target, and provenance before using.
- Do not assume it is the same distribution as the Datamuseum disk.

## Ghidra references

- Ghidra project: https://github.com/NationalSecurityAgency/ghidra
- Z80 language definitions (repository path; check current branch/version):
  https://github.com/NationalSecurityAgency/ghidra/tree/master/Ghidra/Processors/Z80
- SLEIGH documentation:
  https://ghidra.re/ghidra_docs/languages/html/sleigh.html
- Decompiler annotations documentation:
  https://ghidra.re/ghidra_docs/api/ghidra/app/decompiler/DecompInterface.html
- Ghidra issue/discussion lead mentioned in conversation:
  https://github.com/NationalSecurityAgency/ghidra/issues/3107
  This is a lead, not evidence of built-in PolyPascal support.

## Historical product relationship

Turbo Pascal, PolyPascal, and COMPAS Pascal have been discussed as related products/families. Do not infer binary compatibility or identical Z80 code generation without direct evidence. PolyPascal-86/Piccoline is out of scope.

## Evidence status

`org/` files are bit-exact members of Bits:30003287 (VERIFIED 2026-12-24,
above). Whole disk images have not been pulled locally (excavation `.bin`
file fetches were scratch-only under `/tmp`). Generated `.COM` files exist
under `work/` from the cpmemu toolchain (see `PROJECT.md`); runtime
prefix/EOFR facts are recorded there as VERIFIED-BINARY.

## Artefacts in `org/` (received 2026-12-23, provenance CONFIRMED 2026-12-24)

**Provenance (VERIFIED):** all 18 `org/` files match, by SHA-256, the
excavation listing of **Bits:30003287 "PolyPascal v. 3.10 med eksempler
for RC700"** — `https://www.datamuseum.dk/aa/cpm/72/725a95225.html`, whole
disk `https://datamuseum.dk/bits/30003287` (`PolyPascal_v3.10.bin`,
370,688 B). The archive's 9-hex artifact ids are `sha256(file)[:9]`
(verified rule). 18/18 matched by the 2026-12-24 survey; 4/4 spot-re-checked
locally (`PPAS.COM 5f5962397…`, `PPAS.ERM e71471ecd…`, `DATABASE.PAS
92e34776f…`, `PRIMES.PAS b8998a5ae…`). This supersedes the earlier citation
of Bits:30003066 (Piccolo build, different `PPAS.COM` hash `e72cf7502…`,
no demos) — that disk is NOT the source of `org/`. Sibling disk
Bits:30005716 (RC703) carries the identical `PPAS.COM`/`PPAS.ERM` plus
extra documentation/binaries — see `analysis/datamuseum-corpus.md`.

`org/PPAS.COM`, `org/PPAS.ERM`, and `org/PRIMES.PAS` were added by the owner on 2026-12-23; the full distribution (13 further `.PAS` sources, `INSTALL.COM`/`.DAT`/`.TRM`, `PPAS.HLP`) was added the same day. The `.PAS` set includes standalone programs (`CALC`, `CROSSREF`, `DATABASE`, `HEXDUMP`, `QSORT`, `INSTALL`) and PolyFile 1.10 modules (`DATMAN`, `NPFKEY`, `ADDKEY`, `DELKEY`) that are `{$I}` includes into `DATABASE.PAS`. Most sources use `{$R-}`; `DATABASE.PAS` uses `{$A+,C-,R-,V-}` and `HEXDUMP.PAS` `{$A+,R-,S+}`. Byte facts verified 2026-12-23 are in `PROJECT.md` (V3.10 banner at `0x203F`, Danish `PPAS.ERM`, prime-sieve `PRIMES.PAS`). Hashes: `hashes/org.json`. The owner confirms `PPAS.COM` is a configured copy; the "unconfigured copy" string at `0x29A7` is printed conditionally and does not prove otherwise (an earlier inference from its presence was wrong). Compile procedure (owner-confirmed): `PPAS`, then `L PROGRAM`, `P`, `Q` — see `PROJECT.md`.


## Danish manual — downloaded and inspected 2026-12-23 (DOCUMENTED)

- Datamuseum, *SW1402 PolyPascal 3.11 — Brugervejledning*:
  https://datamuseum.dk/bits/30003926 — the URL returns the PDF
  directly (16,051,535 bytes, 308 pages, OCR layer; SHA-256 and
  metadata in `hashes/manuals.json`). Local copy:
  `docs/manuals/SW1402_PolyPascal_3.11_Brugervejledning.pdf`
  (gitignored, copyrighted scan). Extracted with `.venv` PyMuPDF.
- **High-quality OCR for agent memory:** `docs/manuals/manual_ocr.txt`
  (gitignored, 308 pages, 394,726 bytes) produced 2026-12-23 by
  `tools/ocr_manual.py` — venv PyMuPDF render at 300 DPI + Docker
  image `polypascal-ocr` (Tesseract 5.3.4, dan+eng). Verified
  markedly better than the PDF's embedded OCR on the same pages
  (coherent Danish, correct memory-map tables). Search it first
  (`grep -n`) before re-extracting anything from the PDF.
  Reproduce: `docker build -t polypascal-ocr:latest -f tools/ocr.Dockerfile .`
  then `.venv/bin/python tools/ocr_manual.py`.
- **Version warning:** this manual is **PolyPascal 3.11, rel. 1.2**
  (PDF title/metadata), while `org/PPAS.COM` is **V3.10**. Use it
  for documented layout/commands, but do not assume 3.11 runtime
  bytes or EOFR values apply to the 3.10 binary.
- PolyPascal-80: Zilog Z-80, CP/M 2.2+, >=48K RAM; system is
  ~28K in the Z-80 version (ch. 0, PDF pp. 13-14) — consistent
  with `org/PPAS.COM` at 28,416 bytes. `PPAS.COM` contains the
  run-time library, screen editor, and compiler; `PPAS.ERM` holds
  compiler error messages. Distribution diskette also lists
  `INSTALL.COM`, `PRIMES.PAS`, etc. (PDF pp. 3, 14-15).
- Startup: run `PPAS`; it prompts `Include error messages Y/N!?`
  to load `PPAS.ERM` (PDF p. 17). `INSTALL.COM` inserts
  system-dependent parameters and must be run first on an
  uninstalled copy (PDF p. 15). The owner confirms `org/PPAS.COM`
  is configured, so the unconfigured-copy notice string in the
  binary is a conditional message, not a state marker.
- `PROGRAM <filnavn>, <start>, <slut>` (PolyPascal-80, PDF pp.
  30-31): before compiling it writes a copy of the run-time
  library to the file — the runtime always occupies the first
  part of a program file. `<start>` must not be below the end
  of the runtime program part (EOFR); if omitted, EOFR is
  chosen automatically. `OBJECT` generates no runtime library
  (default extension `.CHN`).
- Memory map, ch. 24.2 (PDF pp. 164-166): for a program file,
  `0000-00FF` CP/M + run-time work area, `0100-EOFR` run-time
  program part, `EOFR-SOFP` unused / user machine-code routines,
  `SOFP-EOFP` object code. **EOFR is not given numerically** —
  it must be measured from binaries. `execute` loads a `.COM`
  at `$100` and starts it at `$100` (ch. 19, PDF p. 134).

## PolyPascal manual (web-search verified)

- RC700.dk, *PICCOLINE – PolyPascal – Brugervejledning (1985)*:
  https://rc700.dk/files/documentation/PICCOLINE_PolyPascal_Brugervejledning_1985.pdf
- The manual explicitly distinguishes **PolyPascal-80** (Zilog Z80, CP/M 2.2 or higher) from **PolyPascal-86** (8088/8086/80186/80286, CP/M-86/MP-M-86/Concurrent CP/M-86).
- Its distribution-diskette section says `PPAS.COM` is the PolyPascal system and includes the runtime library, screen-oriented editor, and Pascal compiler. `PPAS.CMD` is the corresponding CP/M-86 file.
- This is useful documentary evidence, but it is a 1985 Piccoline manual covering both editions. The project target remains the Z80/CP/M-80 edition.
- Search result reference: `turn785306search35` (manual page discussing the distribution diskette); `turn785306search37` (manual discussion of PolyPascal-80 `execute` loading a `.COM` at `0100h` and starting it at `0100h`).
- Ghidra officially lists Z80 as a supported processor. Its Z80 language definition declares a generic `default` compiler spec, not a PolyPascal-specific compiler model:
  https://github.com/NationalSecurityAgency/ghidra/blob/master/Ghidra/Processors/Z80/data/languages/z80.ldefs
- Ghidra SLEIGH documentation explains that processor instruction semantics are translated into p-code, which underpins decompiler data-flow analysis:
  https://ghidra.re/ghidra_docs/languages/html/sleigh.html

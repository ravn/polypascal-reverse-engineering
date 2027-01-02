# Project: PolyPascal-80 (Z80 / CP/M-80) reverse engineering

Project-specific brief for this repo. `AGENTS.md` is the generic,
cross-project mirror of https://github.com/ravn/AGENTS.md — verified
byte-identical to the canonical file on 2026-12-23, so do not edit it
here; edit canonical first, then propagate. This file + `CLAUDE.md`
carry everything project-specific.

## Scope

- **In:** PolyPascal-80 for Zilog Z80 / CP/M-80, generated `.COM` files.
- **Out:** PolyPascal-86 / Piccoline (8086/8088/80186/80286, CP/M-86).
  Documentary reference only, never mixed into the target dataset.

## Long-term goal (owner, 2026-12-23)

**Complete coverage of all code-generation paths in the compiler.**
Every construct, operator, statement form, and compiler-flag
variant that can change the emitted code gets a minimal specimen
source plus its generated `.COM`, with the pattern recorded in
`analysis/`. Parallel goal: progressively describe and name
runtime routines as evidence appears (`analysis/runtime-routines.md`),
without a full reverse engineering now. The coverage matrix
lives in `TODO.md` section C; an uncovered path is a gap to
close, not a curiosity.

## Verified from actual files (2026-12-23, `org/`)

These are VERIFIED-BINARY unless labelled otherwise:

- `org/PPAS.COM` — 28,416 bytes, SHA-256
  `5f5962397d663370e59e5670602a31e3626a0cd061dfdcb61f00bceaba1805f4`.
  Embedded banner at file offset `0x203F`:
  `PolyPascal-80 V3.10 (CP/M Standard Version)`, copyright 1985
  PolyData MicroCenter A/S. First bytes: `C3 01 1F` = `JP 0x1F01`
  (load address `0x0100` assumed, conventional for CP/M `.COM`);
  bytes after the jump look like a data table, not code. Entry target
  `0x1F01` is itself `JP 0x20D0`.
- The owner confirms this copy **is configured** (CONFIRMED-BY-OWNER).
  The embedded text at offset `0x29A7` ("This is an unconfigured
  copy … run the INSTALL program") is present in the binary as a
  NUL-terminated string printed conditionally; its presence alone
  does not prove the state of a copy. Earlier notes inferred
  "unconfigured" from the string — that inference was wrong.
- Compile procedure (owner-confirmed, consistent with manual ch. 1.2
  and 4.3): from CP/M run `PPAS`, then `L PROGRAM` (loads
  `PROGRAM.PAS` into the work buffer), `P` (compiles; bare `P` uses
  the work-file name, producing `PROGRAM.COM`), `Q` (quit). All
  commands may be abbreviated to their first letter. `PPAS PROGRAM`
  as a single CP/M command line is an owner suggestion only — the
  manual documents only `PPAS` and `PPAS +` (ch. 1.1); untested.
  VERIFIED-BINARY (2026-12-23, cpmemu): the V3.10 binary has no
  `Include error messages Y/N!?` prompt — a stray `Y` is answered
  `What?`. The session is just `L`/`P`/`Q`.
- INSTALL only adapts the editor's (non-standardised-at-the-time)
  terminal escape sequences, per the owner (CONFIRMED-BY-OWNER);
  the manual corroborates the editor/terminal focus (cursor keys,
  scroll step, block attributes, ch. 3) with a few minor extras
  (`.BAK` on save, default work-file name, line length). For
  compile-and-run use, `PPAS.COM` is ready as supplied.
- **No debug information** (owner-reported 2026-12-23, "as far as
  he knows"; manual corroborates: the symbol table is internal to
  the compiler, MTOP, never emitted). Consequence: variable
  addresses, routine boundaries and flag effects must be inferred
  from generated `.COM` files and behaviour — as already done for
  the `FC72h/FC74h/FC76h` globals in `analysis/integer-ops.md`.
  Do not expect symbol files, listings, or line tables.
- CP/M-80 environment: **cpmemu 4.16.1** (`avwohl/cpmemu`, CP/M 2.2,
  Z80, host-directory drives, runs a `.COM` directly) built from
  source in `tools/cpmemu.Dockerfile` as image
  `polypascal-cpmemu:latest` (136 MB). PPAS reads the keyboard via
  BIOS CONIN, not BDOS 1, so `docker run` needs `-i` or the guest
  sees EOF immediately. Native wrappers: `tools/ppas <NAME>`
  (compile `samples/source/<NAME>.PAS` -> `work/<name>.com`),
  `tools/runcom <work/file.com>` (run, stdout only),
  `tools/verify_primes.sh` (compile + run + oracle check).
  `tools/memdump <file.com> [input]` additionally runs with
  cpmemu `--save-memory` and writes a 64 KiB raw dump. Verified
  2026-12-23: after `P`, the in-memory staging at `0x0100` holds
  the runtime prefix identical to the file for 7,681 bytes
  (file offset `0x1E01`) and then PPAS's own code — the disk
  `.COM` stays authoritative; the dump is for runtime-state
  inspection (vectors at `0x0000`, data area, heap).
  **In-memory compile (`C` = COMPILE, manual ch. 4.1):** `L`,
  `C`, `M`, `Q` generates the complete user program directly
  after the source text in memory (runtime already lives in
  PPAS's image) and prints a memory map — `Code:`/`Free:`/`Data:`
  with hex start-end ranges, also printed by `M` (MEMORY).
  `tools/ppas_mem <NAME>` does this with `--save-memory` and
  extracts the Code range to `work/<name>.memcode.bin`. Verified:
  SUBDIV code at `0x7C14` (150 bytes), `Data: 12 bytes
  (FCF4-FD00)`; patterns identical to the file version, but
  the stub uses PPAS-relative parameters (`LD HL,07080h` =
  PPAS image end, `LD A,0`) and Data sits at the printed
  range. Prefer `ppas_mem` for pattern work: no runtime
  prefix to skip, address printed by the compiler itself.
- `org/PPAS.ERM` — 2,432 bytes, SHA-256
  `e71471ecdb59feb406ac75fa916b76df5072327bcfade967e9b5f0819140d665`.
  Danish error-message table (`&Atype`, `&Budtryk`, …) referenced by
  name from `PPAS.COM` (`PPAS    ERM` at offset `0x1F19`). CRLF line
  endings, 123 lines.
- `org/PRIMES.PAS` — 1,198 bytes, SHA-256
  `ebae2c8ea2ee85ed38214948323f4820fd0078672fda3843a2bd4f0ef22c2714`
  (originally 1,280 bytes padded with 82 trailing `0x1A` CP/M-EOF
  bytes, SHA-256 `b8998a5aefe57ce3e37f12cdab31befc6fbba6de11115593afdbd1441439681a`;
  owner stripped the padding from all `org/*.PAS` on 2026-12-24 so
  they are pure text files — padding was always contiguous trailing
  bytes only, VERIFIED per file).
  A single specimen source: sieve of primes to 30,000, `{$R-}`,
  CRLF.
  **Owner, 2026-12-23 (CONFIRMED-BY-OWNER):** `{$R-}` — the flag
  that disables range checks (array indexing and scalar
  assignments, DOCUMENTED Appendix C) — was the most-used
  compiler flag in production. Consistent with PRIMES.PAS
  itself using `{$R-}`.
  **Oracle use (owner) — VERIFIED 2026-12-23:** compiled and run
  under cpmemu; output byte-matches the independent expected output
  in `samples/source/PRIMES_expected_output.txt` (3,246 width-8
  fields: 1 and 2 assumed prime by the source, then odd primes
  3..29989; generated by trial division, not the source's marking
  sieve; 25,970 bytes ending CR LF as CP/M `writeln` emits, SHA-256
  `7b8e6fc23ea351998aa6db0f11933f9265a66b12d68b6fbdbc3c9c59d006d3a2`).
  The toolchain (compile + run) is proven end to end; reproduce with
  `./tools/verify_primes.sh`. Output semantics cross-checked with a
  second, independent algorithm (sieve of Eratosthenes): exactly
  `{1} ∪ {primes 2..29989}`, ascending, no duplicates — see
  `samples/source/README.md`.
  Working copy for the emulator: `samples/source/PROGRAM.PAS`
  (1,198 bytes, SHA-256
  `ebae2c8ea2ee85ed38214948323f4820fd0078672fda3843a2bd4f0ef22c2714`)
  — byte-identical to `org/PRIMES.PAS` (the owner stripped the 82
  trailing `^Z` (0x1A) EOF-padding bytes from `org/` on 2026-12-24;
  `samples/source/PRIMES.PAS` still preserves the original padded
  1,280-byte file).

## Runtime prefix — VERIFIED-BINARY (2026-12-23; boundary fixed 2026-12-24)

- Runtime occupies **0x0100-0x1F00 (7,681 bytes)**; user code starts at
  **0x1F01** (file offset 0x1E01). VERIFIED-BINARY 2026-12-24 three
  ways: startup stub `LD SP,0100h` (31 00 01) at file 0x1E01 in every
  generated `.COM`; the stub ends `JP <main>` into user code; PPAS
  `memcode` logs report `Code: … (1F01-…)`. The earlier "7,694-byte /
  0x1E0E boundary" was wrong — 7,694 is only the **byte-identical
  length between two generated builds** (compare_prefix.py), which
  runs 13 B into the shared startup stub, not the runtime boundary.
- Against `PPAS.COM` itself the prefix is identical from offset 5 to
  `0x1E01`; only bytes `0x03-0x04` differ (`90 90` in `PPAS.COM` vs
  `00 00` in generated files). Meaning now EXPLAINED (2026-12-24): that
  word is the INSTALL `pstwd` magic — INSTALL refuses to patch a file
  without `$9090` there, and the compiled program correctly carries
  zero (it is not an installer target). Owner-report "byte-identical
  runtime prefix" is therefore VERIFIED-BINARY across offsets 0-2 and
  5-`0x1E00` (5-byte entry jump + runtime), modulo the config head
  documented in the next section.
- Catalogue coverage: 138 named routines cover everything from
  0x0325 up (adjacency attribution); the head `[0x100,0x325)`
  (549 B) is partly characterised: **RAM `0x100-0x263` (356 B) is the
  INSTALL config head** (entry jump + `edofs`/`pstwd` + `f2` + termname
  + geometry + escape sequences; present in every generated `.COM`
  too, copied verbatim from the compiler's own config — VERIFIED-BINARY
  2026-12-24), and RAM `0x1F04-0x2023` (tail block: rdelay, altkey,
  flags, filenames) sits inside the "user code" region of `PPAS.COM`
  itself. Remaining uncharacterised: `0x264-0x324` (193 B) — open item.
- Compiler is one-pass with little optimisation (owner report,
  still untested).

## Installer & patch area (VERIFIED-BINARY 2026-12-24)

Owner brief: INSTALL.PAS is an interactive installer that modifies
PPAS.COM to match the user's machine, with a terminal-type database and
probably a patch area. All three confirmed — see
`analysis/installer.md` (+ `analysis/installer-trm.md`,
`analysis/installer-config.json`, `tools/parse_install.py`):

- INSTALL writes a 676-byte config record **inside PPAS.COM**:
  364 B head at file offset 0 (overlapping the entry `JP 1F01h`;
  `edofs=0x1F01` doubles as anchor, `pstwd=0x9090` magic at offset 3 —
  this explains the old "90 90 @ 0x03-04" note) + 312 B tail at
  `edofs+3−256 = 0x1E04` (contains the `PPAS    ERM` string once
  "found" at 0x1F19 — it is the `ermstr` field, not code). The
  vendor-documented *user patch area* is only the 128 B subfield at
  mem `01EC`..`026B` (record bytes 236..363, i.e. the last 128 B of
  the 332-B head part) — see `analysis/installer-doc.md`.
- Terminal database: `INSTALL.TRM` (40 × str31 names) + `INSTALL.DAT`
  (40 × 590 B records); typed `FILE OF` files carry a 4-byte
  `count,recsize` header — first verified instance of that format.
- `org/PPAS.COM` config is byte-identical to DAT record 3,
  "Regnecentralen RC-702/RC-703" — full 590/590 BYTES: head part
  (file 32, 332 B) spliced to tail part (file `0x1E04`, 258 B) —
  INSTALL.DAT stores the two COM blocks contiguously. The shipped
  copy was installed from this very database.
- Unconfigured marker: `termname` length byte 0; message string at
  PPAS.COM `0x29B8` ("***** This is an unconfigured copy of PolyPascal
  *****").
- CP/M-86 "Installation Notes" (owner pointer Bits:30005317 — an OCR'd
  PDF, 8086-only) cached in `archive_cache/`; its CP/M-80 twin surfaced
  as clean text `INSTALL.DOC` (Bits:30005922/30002863, cached) —
  extracted into `analysis/installer-doc.md`: full config table
  (mem `0120H..026BH`), 11 driver vectors @`01D6`, 128-B user patch
  area @`01EC`, driver register contract (out C / in-status A / GOTOXY
  E,D), alternate-keyboard function-number table, CP/M-80 vs -86 diff.
  The RC-702/703 DAT record ships a hand-written Z80 driver *inside*
  its patch area (PP-ENTRY `01EC`/PP-EXIT `020D` in `org/PPAS.COM`) —
  PolyData's own reference driver.

## Fingerprinting (VERIFIED-BINARY 2026-12-24)

Owner idea: use install fingerprints to infer the compiler version of a
random binary later. Tool `tools/fingerprint.py` + DB
`analysis/fingerprints.json` + doc `analysis/fingerprinting.md`:

- `build_id` (runtime prefix hash, config head + `pstwd` zeroed) is
  shared by all 5 cached archive PPAS.COM copies AND programs compiled
  by our copy — one runtime lineage, all advertising `V3.10`.
- `body_id` (everything above the prefix, tail config zeroed)
  separates two body families: ours+RC700 (`f95b292b7`) vs
  Piccolo+Butler+JET80 (`ba33aae40`), ~13.9 KB apart at file
  `0x3400+`. **SOLVED (2026-12-31):** the entire ~13.9 KB diff is a
  single **+3-byte bugfix** in `SCROLL_DEL_LINE` (`04_EDITOR.ASM:1905`,
  `373FH`): `LD D,00H` -> `XOR A; LD (STATUS_MODE),A; LD D,A`
  (resets status row when scrolling via CRLF without `DELLIN`),
  shifting all subsequent addresses by +3 (`0` unexplained diffs in
  `0x3644..0x6E44`). `disasm/` builds both byte-identically via
  `IFDEF FIX_SCROLL_STATUS`. Also verified: `org/INSTALL.COM`
  (`edofs=0x1EFF`) matches `org/PPAS.COM` at `shift -2` (80.3% in
  `0x0200..0x1E00`) — i.e., an earlier PolyPascal-80 build, not COMPAS.
  RC700 copy vs ours: 1 byte in the whole file (`colblin` 255->0 at `0x55`).
- Butler + JET80 copies carry terminals NOT in INSTALL.DAT (`'Butler'`,
  `'AMPEX 210 (emulering: A210)'`) → custom installs exist beyond the
  17 database entries.
- Compiled programs inherit the config head verbatim (only `pstwd`
  zeroed), so a random `.COM` names its compiler's installed terminal.
- Variants cached in `archive_cache/ppas_variants/` with provenance
  JSON (owner archive rule).

## Piccolo IMD-disks og cpmtools-diskdef (VERIFIED-BINARY 2027-01-02)

`archive_cache/Bits30005686_LK-stat_v1.00_Piccolo.imd` (IMD 1.18,
79 KB, sha256 `f53d5c6c3d90d1b4d84efde8a4dd418028a539b60b3d32b73304f85611882e26`)
er et Piccolo CP/M-disk med LK-stat v1.00 (Danmarks Lærerhøjskole 1985,
"Laererkursus-85: Skolen i informationssamfundet"), kompileret med
PolyPascal-80 V3.10 fix0 (entry JP 0x1EF7).

Korrekt cpmtools-diskdef (VERIFIED — `cpmls -f piccolo270` lister alle filer;
`cpmcp` ekstrakter `LK-STAT.COM` med korrekt start-bytes `C3 F7 1E`):

```
diskdef piccolo270
seclen 512
tracks 72
sectrk 9
blocksize 2048
maxdir 64
skew 2
boottrk 4
end
```

Tilføjet til `~/.local/share/diskdefs`. Udtræk:
`cpmcp -f piccolo270 <imd> 0:<fil> <dst>`

Filer på disken: `LK-STAT.COM` (38656 B), `LK-STAT.000` (18688 B),
`LK-STAT.001` (17408 B), `LK-STAT.DOC`, `README.DOC`, `FA85.DAT`,
`FUA79.DAT`, `FUA83.DAT`, `KARAKTER.DAT`.

LK-STAT bruger **to overlay-filer** (`.000` og `.001`) — VERIFIED
overlay-mekanisme i praksis. Decompileren håndterer dem korrekt:

```python
overlays = {
    'LK-STAT.000': open('work/lkstat/LK-STAT.000','rb').read(),
    'LK-STAT.001': open('work/lkstat/LK-STAT.001','rb').read(),
}
src, g = decompile(data, name='LK-STAT', overlays=overlays)
```

Ekstraherede filer ligger i `work/lkstat/` (gitignoreret).

## Editor (unexplored region)

CONFIRMED-BY-OWNER 2026-12-24: "hovedparten af driverne bruges af
editoren som vi ikke har kigget på endnu" — most terminal drivers are
consumed by the EDITOR, which we have not examined yet. Editor code
lives in `PPAS.COM` above the runtime; its prompt strings ('Help file
not found', 'No block is marked', 'Read which file?') cluster at file
`0x3400+`. The config tail fields (`altkey`, `rdelay`, `hlpstr`) and
the TRM/DAT escape sequences are the editor's terminal-driver
interface — candidates for the reverse-mapping exercise when the editor
gets its pass.

## Status / next actions

1. ~~CP/M-80 environment~~ done: cpmemu in Docker, wrappers in
   `tools/`; `./tools/verify_primes.sh` passes. ~~`org/` provenance~~
   done 2026-12-24: all 18 files SHA-256-match Bits:30003287
   (RC700 "med eksempler" disk) — see `SOURCES.md`.
2. Generate at least three `.COM` files (empty/minimal, arithmetic,
   control flow), including a compile of `PRIMES.PAS` on a copy.
   Done: corpus in `TODO.md` section C is complete (36/36, incl.
   `35_builtin_sweep` and `36_operator_sweep`, added 2026-12-24).
3. ~~Runtime prefix measured~~ done: 7,694-byte common prefix,
   EOFR = `0x1F01` for V3.10 (see above). Still open: per-output
   patching in the `0x1E0E-0x1F00` gap.
4. Decompiler: `tools/ppas_decompile.py` reconstructs PRIMES,
   QSORT, CALC and CROSSREF with 0 normalized instruction-stream
   diffs after recompile (see `analysis/decompiler.md` and
   `analysis/codegen-model.md`). Nested procedures support
   arbitrary declaration depth. Compiler quirks and bugs are
   recorded in `analysis/compiler-quirks.md`. Next: Ghidra
   baseline. See `TODO.md`, `PROJECT_NOTES.md`, `analysis/`.

## Evidence labels

Use in notes/reports: CONFIRMED-BY-OWNER, VERIFIED-BINARY,
DOCUMENTED, HYPOTHESIS, ILLUSTRATIVE. Never invent addresses,
routine names, runtime lengths, or compiler behaviour; a common
prefix is evidence, not proof of a runtime boundary.

## Tooling (verified)

### Starting on a fresh machine

Everything needed is in git except `work/` (gitignored build area)
and `docs/manuals/*.pdf` (hash in `hashes/manuals.json`).
Bootstrap, in order:

1. `python3 -m venv .venv && .venv/bin/pip install -r requirements.txt`
   (PyMuPDF only; run all Python as `.venv/bin/python …`).
2. Docker images: `docker build -f tools/cpmemu.Dockerfile -t
   polypascal-cpmemu:latest .` and `docker build -t
   polypascal-ocr:latest -f tools/ocr.Dockerfile .` (OCR only
   needed to regenerate `docs/manuals/manual_ocr.txt`).
3. Ghidra 12.2 release zip `ghidra_12.2_PUBLIC_20261016.zip`
   (upstream Ghidra releases; URL not recorded — verify by zip
   name/date). Unzip to `work/ghidra/` (container stack used by
   `tools/ghidra_fidb.sh`; the script unzips the Jython extension
   itself) and to `work/ghidra-mac/` (native GUI stack,
   `tools/ghidra_mac_gui.sh`). Native GUI also needs OpenJDK 21+
   on PATH and Terminal Screen Recording + Accessibility grants
   (owner-only; see `analysis/ghidra-notes.md`).
4. sjasmplus v1.24.1 (`tools/verify_ppas.sh` kræver det): byg fra
   kilde og placer binæren i `tools/mac/sjasmplus` (gitignoreret):
   ```
   git clone https://github.com/z00m128/sjasmplus.git
   cd sjasmplus && git checkout v1.24.1
   make USE_LUA=0
   cp sjasmplus /path/to/polypascal80-ghidra/tools/mac/sjasmplus
   ```
   Fallback: `docker build -t sjasmplus:latest -f tools/sjasmplus.Dockerfile tools/`
   (bruges automatisk af `verify_ppas.sh` hvis `tools/mac/sjasmplus` mangler).
   Verificer: `./tools/verify_ppas.sh` → `IDENTICAL (28416 bytes)`.
5. Regenerate oracles in `work/`: `tools/ppas_mem <NAME>` writes
   `work/<name>.memcode.bin` (decompiler input); `tools/ppas
   <NAME>` writes `work/<name>.com`. Smoke test:
   `./tools/verify_primes.sh` (compiles PRIMES, byte-checks its
   output against the independent oracle).
6. Resume point: `CLAUDE.md` "Next task" + `TODO.md` §H/§J.
   All 8 reconstruction targets are pinned in
   `samples/generated/`; decompiler work is frozen (anti-loop
   rule) — see `analysis/decompiler.md`.

- **Python: use the venv only.** `python3 -m venv .venv` then
  `.venv/bin/pip install -r requirements.txt`; run everything as
  `.venv/bin/python …` (system python 3.9.6 has no project deps
  and must not be used for project work). `Docker` (29.10.2,
  daemon up) hosts `polypascal-ocr` and `polypascal-cpmemu`
  (build with `docker build -f tools/cpmemu.Dockerfile -t
  polypascal-cpmemu:latest .`).
- `tools/compare_prefix.py` — compiler vs generated `.COM` prefix
  comparison, JSON report. Validated by 8 synthetic-fixture tests
  in `tools/test_compare_prefix.py` (all pass, 2026-12-23):
  `.venv/bin/python tools/test_compare_prefix.py -v`.
- **Decompiler harness trio** (VERIFIED on install2, 2026-12-24):
  `tools/ppas_enum.py <name>` = per-proc OK/FAIL table +
  `SUMMARY n OK / m FAIL` line (the anti-loop metric);
  `tools/ppas_trace.py <name> <entry-hex>` = one proc: emitted
  lines + full traceback (family root-causing);
  `tools/ppas_dump.py <name> <lo-hex> <hi-hex>` = decoded
  instruction listing over a window (the "dig before probing"
  byte re-read). All read `work/<name>.memcode.bin` through
  `tools/ppas_decompile.py`.
- `z80dasm` 1.2.0 is available locally for quick linear disassembly
  of small regions (not a substitute for Ghidra).
- **Z80 assembler (historical): `pasmo` (retired 2026-12-30).**
  `tools/pasmo.Dockerfile`, `tools/verify_runtime.sh`,
  `samples/source/RUNTIME.ASM`, and `ppmath48*.asm` were retired on
  2026-12-30 (preserved in git history) in favor of **`sjasmplus`**
  and `disasm/PPAS.ASM`. See `analysis/runtime-asm.md` for historical
  notes. (The `uasm:latest` image is **x86-only** — do not use it
  for Z80.)
- **llvm-objdump (llvm-z80)** uses the backend's own
  `Z80Disassembler` (`llvm/lib/Target/Z80/Disassembler/
  Z80Disassembler.cpp`); verified by the owner on a real
  clang-z80 ELF object (`autoload-in-c/clang/rom.o`): correct
  `ld a,$8`, `call`, `ret c`. Right choice for ELF/clang-z80
  objects; not a replacement for z80dasm on raw .COM prefixes
  (unverified here).
- **Z80 assembler for `disasm/PPAS.ASM`: `sjasmplus` (2026-12-28).**
  `disasm/` (complete 28,416-byte disassembly of `org/PPAS.COM`,
  `0100H..6FFFH`, with `MODULE CFG/MONITOR/EDITOR/COMPILER`, `STRUCT`s,
  `dp`/`dc`, macros, and `ASSERT`ed boundaries) is assembled with
  **`sjasmplus`** (`USE_LUA=0`, `DEVICE NOSLOT64K`). `tools/verify_ppas.sh`
  auto-detects native `tools/mac/sjasmplus` (gitignored macOS arm64
  binary), `PATH`, or Docker `sjasmplus:latest`
  (`tools/sjasmplus.Dockerfile`) and verifies `IDENTICAL (28416 bytes)`
  for both `org/PPAS.COM` and `PPAS_30003066_e72cf7502.COM`
  (`-DFIX_SCROLL_STATUS`).
  See `analysis/random-generator.md`, `analysis/editor-architecture.md`,
  `analysis/compiler-codegen.md`, and `analysis/compas-polypascal-family.md`.
- **Ghidra 12.2** installed at `work/ghidra/ghidra-12.2` (runs in
  `eclipse-temurin:25-jdk --platform linux/amd64`, repo bind-mounted
  at /proj; Jython extension unzipped in-tree). Scripts in
  `ghidra_scripts/`; see `analysis/ghidra-notes.md` for the full
  verified trap list. `tools/ghidra_fidb.sh [TARGET]` builds
  `work/ghidra/PolyPascal80.fidb` (221 runtime functions) and proves
  recognition: fresh vanilla HEXDUMP import -> stock Function ID
  analyzer matches 10/86 functions and labels them with vendor names
  (`ppas_close_file` etc.). `--apply` reuses the cached fidb for
  fast iteration; the apply stage KEEPS its Ghidra projects
  (`work/ghidra/projects/HEXDUMPFID.gpr` etc.) so results can be
  opened in the GUI - see `analysis/ghidra-fidb-guide.md`. The
  container runs `tools/ghidra_fidb_inner.sh`
  via bind mount - never inline `bash -c` (silent partial execution,
  root-caused 2026-12-26).
- Danish manual SW1402 (PolyPascal 3.11, rel. 1.2) downloaded from
  https://datamuseum.dk/bits/30003926 to
  `docs/manuals/` (gitignored, 16 MB OCR PDF, hash in
  `hashes/manuals.json`); DOCUMENTED facts extracted into
  `SOURCES.md`, `analysis/manual-findings.md` (ch. 15, 17, 19-25),
  `analysis/abi.md`, `analysis/patterns.md` (P1-P10 predictions),
  and `analysis/runtime-map.md`. Note the 3.11 vs 3.10 version
  difference — manual ABI/layout is a hypothesis until verified
  against generated `.COM` files.
- High-quality OCR text of the manual: `docs/manuals/manual_ocr.txt`
  (gitignored, 308 pages) from `tools/ocr_manual.py` — venv
  PyMuPDF @300 DPI + Docker `polypascal-ocr` (Tesseract dan+eng).
  Grep it first; it beats the PDF's embedded OCR layer. Supports
  `--pdf`, `--out`, `--lang`, and `--split-2up` (used for
  `docs/manuals/bls_pascal_1981_ocr.txt` and
  `docs/manuals/compas_2.1_addendum_1983_ocr.txt`). A/B-tested against
  Apple Vision (`tools/ocr_vision.swift`): Tesseract 300 DPI beat
  Vision on Danish `æ/ø/å` and faint dot-matrix word completeness.
- `tools/ppas_procdiff.py` — canonical per-proc instruction-stream
  diff (host vs DEC memcode images; `com` mode for disk-compiled
  INSTALL-family). Clean = hunks==0; measured per-program counts in
  `analysis/gap-analysis.md` §1.
- Z80 value oracle: pip `z80` (Mendetz) runs real prefix bytes from
  `work/program.com` — used to CONFIRM INT_DIV/INT_MUL/INT_MOD
  semantics (2026-12-26). GOTCHA: METADATA claims Requires-Python
  >=3.7 but the code uses py3.10 syntax (`str | None`,
  `typing.TypeAlias`); on this py3.9 venv the installed copy is
  patched (`from __future__ import
  annotations` in every `z80/*.py`; `WritableBytes`/`Bytes` as
  tuples, not `typing.Union` — py3.9 rejects `isinstance` against
  subscripted generics). The `pyz80` PyPI package is a CP/M
  assembler, NOT an emulator — do not confuse.
- **pasmo DOES support macros + LOCAL** (corrects an earlier
  "no macro support" note, 2026-12-26). The dot-prefixed forms
  `.MACRO`/`.macro` are REJECTED ("Macro name expected"); the
  working syntax is dotless `name macro [params]` ... `endm`
  (or `macro name`). `LOCAL lbl` inside a macro uniquely-ifies
  `lbl` per expansion (verified: same macro expanded twice with
  LOCAL assembles clean; without LOCAL it is a duplicate-label
  error). `LOCAL` is valid inside a `macro`, `rept`, `irp` or
  dotless `proc`...`endp` block (manual §LOCAL: "The block may be a
  MACRO, REPT, IRP or PROC directive"); outside any such block it
  errors ("non existent local level"). Dotless `proc`/`endp` DO
  work with `LOCAL` (probe 2026-12-26); the DOTTED form `.proc`
  crashes pasmo ("unexpected exception" — upstream bug, do not use
  dotted block directives). Macros are
  deliberately NOT used in `RUNTIME.ASM`: the file's value is
  byte-for-byte literal transparency (each address byte <-> one
  visible instruction) and its `L_XXXX`/`r_XXXX` labels double as
  hex cross-references the owner reads in a raw dump. Macro
  bodies hide instructions behind expansion (breaking that
  transparency and the per-instruction pseudo-Pascal comments),
  and `LOCAL` labels would drop the address encoding. `LOCAL`
  also gives only local *labels*, not stack-allocated variables —
  there is no stack-frame ABI in this runtime, so the MASM-style
  "local variables" benefit does not exist here. Readability is
  instead delivered by the converter: routine names, blank line
  after each unconditional `ret`, and fixed-column pseudo-Pascal
  per-instruction comments.
  **No MASM-style dotted locals** (VERIFIED 2026-12-26): the
  `x:` + `.y:` -> `x.y` idiom does NOT hold. `.y` is a FLAT global
  whose literal name starts with `.` — the preceding parent label
  neither prefixes nor scopes it. Probe: `X:`/`.y:` then `jr X.y`
  -> "Symbol 'X.y' is undefined", while `jr .y` resolves (even
  after an intervening `Other:` label). Numeric local labels
  (`1:`/`1b`) are also unsupported ("Invalid numeric format").
  Reusing the same `.loop` name under two parents is a duplicate
  definition error, and a `.loop` under one parent leaks to
  references under the next (no scope reset). So dotted labels
  cannot delimit blocks either. Truly-local labels exist via
  `LOCAL` in a block (verified: two macros each with `LOCAL loc`
  both assemble; `jr loc` outside them -> "Symbol 'loc' is
  undefined", while a non-LOCAL macro label stays global and
  reachable) OR via **`--alocal` mode**: with that CLI flag every
  `_`-prefixed label is local up to the next non-local label
  (manual; verified 2026-12-26: same `_loop` reused under two
  parent labels assembles with correct per-block branch targets;
  without the flag it is a duplicate error). A cross-scope
  reference to an alocal name is a HARD error ("Symbol '_x' is
  undefined"), never a silent mis-bind — so byte identity cannot
  be broken silently by alocal renames. This is the real analogue
  of the MASM dotted-local idiom (underscore, not dot). Official
  manual cached at `archive_cache/pasmo_0.6.0_pasmodoc.html`
  (pasmodoc.html from github.com/compilersoftware/pasmo, revision
  2022-03-05; sha256 in `archive_cache/PROVENANCE.md`).
- No build system, no CI yet — tests are run by hand.

## CP/M-80 build gotchas (VERIFIED the hard way; enforced by `tools/ppas_check`)

- **8.3 filenames everywhere.** PPAS/CP/M reject names beyond 8+3 with
  the misleading `Error 68 "Fil findes ikke"` (owner hit with
  `{$I DBSBODY_PROBE}`). Applies to program names AND every `{$I}`
  target. `tools/ppas_check` flags these locally before docker runs.
- **EOF must be CRLF-then-^Z.** A file whose content ends `LF ^Z`
  (instead of `CRLF ^Z`) dies as `Error 67 "Programmet kan ikke slutte
  her" line 0`. The `^Z` itself is NOT required — files with no EOF
  padding compile fine (VERIFIED: `samples/source/PROGRAM.PAS`,
  oracle-matched 2026-12-24); `tools/ppas_check` warns but allows.
  Original editor-saved files use `^Z` padding
  (thousands of bytes) — preserve the tail bytes when generating
  variants; never re-join lines across the first `^Z`.
- **Editor input limit ~30,070 B** ("File too big") — split into
  wrapper + `{$I}` body instead of one big file.
- **Single `{$I}` per unit** in V3.10 (see distribution-validation.md
  falsification battery TW1..TW13).
- **Whole-line comment stripping must keep `{$...}`**; a `{$` inside a
  comment is still parsed as a directive.
- **z80dasm 1.2.0 parsing rules** (cost hours of silent mis-walks):
  hex immediates contain letters — match operands with
  `([0-9a-f]+)h`, never `\d+h`; relative jumps print `$+n`/`$-n`
  (decimal, PC-relative); conditional jumps `jp cc,<hex>`; no stdin —
  write a temp file and pass it with `-g <origin>`; unknown bytes
  print as `defb`.
- **String-marker anchoring works** (owner: "put string konstanter
  ind ... lede efter dem i koden"): inject `WRITELN('ZM<nn> <name>')`
  per procedure, rebuild, search length-byte+ASCII in the `.COM` —
  turns naming from inference into measurement (see
  `analysis/database-procedures.md`). OWNER NOTE 2026-12-24: this
  REVERSE mapping (binary -> source, via injected unique constants)
  is the VERIFIED method for the name-anchoring step of the §I
  family-wide exercise with older COMPAS/PolyPascal/Turbo compilers —
  it needs only a compiler that accepts string literals, no symbol
  info, and no decompiler. Reuse it there.
- **PPAS source lines are hard-capped at 126 chars** (VERIFIED
  runtime 2026-12-24: a 134-char `WRITELN` line dies as
  `Error 52 "Strengkonstant ikke afsluttet" ... Line 3 Col 127`
  — the editor buffer physically splits the line, cutting the
  literal before its closing quote). Any generated source
  (decompiler drafts!) must wrap every line at <=126.
- **DEC-file headers must match the org oracle byte-exactly**
  (`PROGRAM name; {$directives}` affect codegen and static
  layout). Never trust the decompiler's synthesized header —
  diff against `org/` line 1 before anything else (cost a
  rebuild round on INSTALL: draft said `install2 {$A+,R-,S+}`,
  org says `install {$A+,R-}`).
- **DEC idiom** (DATMAN..INSTCRT precedent): `v_XXXX` names ARE
  static addresses — give semantic names via `name: TYPE AT
  v_XXXX` VAR aliases; PPAS allocates statics in declaration
  order (descending addresses), so insert new globals in
  address order, never append; VAR-params emit as pointer
  params (NPFDEC precedent); `buflen` is built-in (no forward
  declaration needed).
- **Memory compile (`L C M Q`) of big sources needs `PPAS.ERM`
  moved off the emulated disk** (Error 70 with it present; restore
  after — `distribution-validation.md`). INSTALL/INCDEC cannot
  memory-compile at all (Error 69, line number drifts between runs)
  → disk compile `P` + `tools/ppas_procdiff.py <host> <dec> com`.
  `tools/ppas_mem` mis-extracts when `mem.log` has duplicate `Code:`
  lines (INCHOST case) — take the LAST match.
- **DATABASE decompiler draft does not compile** (VERIFIED
  2026-12-26): the decompiler's merged-record TYPE model (one CASE
  record shared by datafile/p_nodrec/p_nbfrec layouts) fails PPAS
  type checking with Error 36 ("Uens typer i tilskrivning eller
  parameterliste"), and `collect_procs` misses entries that do not
  match the `pop iy` head pattern (makefile 0x7C6D, initindex
  0x7F53). DBDEC.PAS is therefore `DBS.PAS` renamed to
  proc_XXXX/slot names (byte-identical output — names do not affect
  codegen). Splitting a source via `{$I}` also clears Error 69
  (editor-buffer overflow) that a single file just over ~28 KB hits
  (INSTLDEC precedent). PPAS editor-dump line numbers are offset
  (~2x in single-file dumps) — locate the error site from the
  editor context text, not the reported line number.
- **PolyPascal-80 reserverede ord der ligner feltnavne** (VERIFIED
  2027-01-02, `test_ppas_charfields.py`): `CODE` (inline assembly),
  `COUNT` (fil-builtin) og `KEY` er reserverede identifiers — brug
  dem aldrig som record-feltnavne i testkilder eller decompiler-output.
  `cnt`, `ch`, `idx`, `val` er sikre alternativer.
- **Piccolo 270K diskdef** (VERIFIED 2027-01-02):
  `seclen 512  tracks 72  sectrk 9  blocksize 2048  maxdir 64
  skew 2  boottrk 4` — tilføjet til `~/.local/share/diskdefs` som
  `piccolo270`. Udtræk: `cpmcp -f piccolo270 <imd> 0:<fil> <dst>`.
  Skew=2 er nøglen; boottrk=4 springer cyl 0 (system, mixed geometry)
  og cyl 1 (system) over. IMD-format håndteres direkte af cpmtools.
- **tp3-decompiler overlay round-trip** (VERIFIED 2027-01-02,
  LK-STAT.COM Bits:30005686): `rt2.py` loader nu `.000`/`.001`
  automatisk fra samme mappe. Tre decompiler-bugs rettet:
  (1) Error 80: `const_lines()` skal kaldes EFTER type-propagation
  (char-felter i record-konstanter fik heltalssyntax i stedet for @N).
  (2) Error 37: `pe()` for kald-argumenter skal have `prec=1` så
  char-felter omsluttes af `ord()` ved integer-parametre.
  (3) Error 43: `lval()` skal falde tilbage på `mem_expr` ved
  array-adgang med stride der ikke matcher deklarerede dims
  (string-array workspace-genbrug). Se `test_ppas_charfields.py`.
- **Knowledge lives in git, not in chat** (owner rule 2026-12-24):
  every reusable fact, gotcha, and lesson goes into PROJECT.md /
  CLAUDE.md / analysis/ / tools/ and gets committed, so other sessions
  and machines inherit it.

## Layout

```text
org/            original artefacts as received (read-only, do not edit)
samples/        original-disks/ (to add), extracted/, generated/, source/
hashes/         org.json inventory + README
analysis/       runtime-map, abi, patterns, fingerprints, manual-
                findings, reconstruction-plan, ghidra-notes (filled;
                see each file's evidence labels)
tools/          compare_prefix.py + test, ppas/ppas_check,
                ghidra_fidb.sh + ghidra_fidb_inner.sh, fingerprint.py
```

Preserve originals; all work on copies. `MANIFEST.json` is a
regenerated SHA-256 snapshot of docs/tools/`org/` — regenerate after
edits; it is not a substitute for `hashes/org.json` provenance.
Walk skips `.git .venv archive_cache work .logs bin` and itself
(`MANIFEST.json`); `hashes/` IS included.

**Git-ritual trap (hit twice, 2026-12-28):** `git merge --no-ff -q -F <file>`
inside a long `&&` chain can silently NOT merge (exit 0, nothing
happens). Run the merge as its own command and verify with
`git log --oneline -1` BEFORE `git branch -d`.

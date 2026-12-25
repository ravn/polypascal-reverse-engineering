# Ghidra notes

Status: RUNNING headless (Docker) since 2026-12-26; PPAS identification
demo VERIFIED on HEXDUMP.COM and DMDEC.COM. Ghidra 12.2 tree unpacked
under `work/ghidra/ghidra-12.2/` (gitignored; the `ghidra/` submodule
stays pinned at upstream `8ca9077...` branch `ghidra-12.2`, never
merged into main). Driver: `tools/ghidra_demo.sh <NAME>` reading
`samples/generated/<NAME>.COM`.
Scripts (`ghidra_scripts/`): `ppas80_identify.py` (prefix compare,
naming, function seeding), `ppas80_export_decompile.py` (decompile
every function -> `work/ghidra/<name>_decompiled.txt`),
`ppas80_apply_patterns.py` (pattern annotator, still outside the
pipeline / untested).

## VERIFIED environment recipe (2026-12-26, cost many iterations)

- Docker: `eclipse-temurin:25-jdk` WITH `--platform linux/amd64`
  (Apple Silicon: decompiler natives exist only for linux_x86_64;
  Rosetta fine).
- `-processor z80:LE:16:default`, `-loader BinaryLoader
  -loader-baseAddr 0x100`. Program address = file offset + 0x100
  (addresses in `analysis/runtime-routines.json` are program
  addresses).
- Jython: extension zip must be UNPACKED and must land at
  `Ghidra/Extensions/Jython/` (zip root is `Jython/`). With the
  PyGhidra feature installed, `.py` scripts route to PyGhidra and
  die ("Ghidra was not started with PyGhidra"); our tree has
  `Ghidra/Features/PyGhidra` moved out (`/tmp/PyGhidra.disabled.12.2`).
- Jython hides INTERFACE methods on returned objects
  (`FunctionManager`, `Memory.getRange`, `Listing.disassembleAll`,
  `Instruction.setComment(String)`, `Function.setComment(String)`,
  `DecompileResults.getDecompileOutput`...), but GhidraScript methods
  ARE bound as script globals (`createFunction`, `getFunctionAt`,
  `disassemble`, `removeInstructionAt`, `getInstructionContaining`,
  `toAddr`...). `state` is a GhidraState, not the script. Reflection
  via `obj.getClass().getMethods()` + `m.invoke(obj, Object[])`
  recovers hidden 1-arg overloads (see `set_func_comment`).
- `disassembleAll` and `DisassembleCommand(addr, set, false)` fail or
  stop early; use a per-address `disassemble(addr)` loop guarded by
  `getInstructionContaining` (auto-analysis leaves partial
  instructions).
- Function seeding order matters: remove ALL auto-analysis functions,
  then PPAS_ENTRY@0x100, then MAIN@EOFR BEFORE the runtime routines
  (ppas_exit's final JP flows into MAIN and would swallow it), then
  runtime routines, then CALL-target procedures.

## Identification result - VERIFIED (2026-12-26)

HEXDUMP.COM: entry stub `C3 01 1F`; prefix [0x100,0x1F01) vs
`org/PPAS.COM` same=7679 with diffs ONLY at 0x103/0x104 (known pstwd
patch bytes) -> verdict "PPAS-compiled: runtime prefix byte-identical
..."; 136 runtime routines named, 0 skips; report
`work/ghidra/hexdump_identify.json`.
DMDEC.COM: same verdict, 140 functions, 136 named.

## Decompilation quality (HEXDUMP: 112/130 OK; DMDEC: 122/140)

- `FUNCTION hex` (body @0x1F31, thunk @0x1F1E) decompiles to clean C:
  digit-table lookup `((byte)v & 0xf) + 0x1f21` (the `0123456789
  ABCDEF` literal), SHR-loop via `ppas_right_shift`, string ops via
  `ppas_set_current_string_from_hl` /
  `ppas_copy_literal_into_variable` - semantically matches
  org/HEXDUMP.PAS `FUNCTION hex`.
- Named `ppas_*` runtime helpers decompile as readable C functions.
- KNOWN LIMITATION (root cause NARROWED BY DIAGNOSTIC 2026-12-26):
  MAIN@0x1F01 (and ~17 others) fail with "Bad instruction count
  exceeded: instruction at 0x1fda overlaps instruction at 0x1fd8".
  Listing dump at export time shows the LISTING IS CLEAN there (CALL
  0x16be @1FD8, CALL 0x1e2a @1FDB, ...), and `Function.setBody`
  pruning of the body to [EOFR,END) removed ZERO blocks - so the
  earlier spurious-flow-block hypothesis is FALSIFIED. The overlap is
  produced by the Z80 SLEIGH decoder during the decompiler's own
  re-disassembly, in the neighbourhood of a conditional
  `CALL M,0x0ccd` (bytes `FC CD 0C CC CC` region 1FD0-1FD7, itself
  misaligned data decoded as code). SLEIGH Z80 conditional-CALL
  decoding is the prime suspect; fixing it means patching
  `data/languages/z80.sinc` (ghidra fork available) - not attempted.
  Attempted and ruled out: listing-level overlap repair, setBody
  pruning, per-instruction disassembly order.

## Demo commands

    tools/ghidra_demo.sh            # HEXDUMP (default)
    tools/ghidra_demo.sh DMDEC
    # outputs: work/ghidra/<name>_identify.json, <name>_decompiled.txt

## Function ID database: "Ghidra recognises PolyPascal-80" (2026-12-26)

User-facing guide (how to SEE the matches in the Ghidra GUI):
`analysis/ghidra-fidb-guide.md`.

`tools/ghidra_fidb.sh [TARGET]` builds `work/ghidra/PolyPascal80.fidb`
and demonstrates recognition of a FRESH vanilla import against it.

Pipeline (all Ghidra 12.2 headless, same container recipe as above):

1. **Stage** `work/ghidra/fidb_src/` with compiled PPAS programs
   (HEXDUMP.COM, DMDEC.COM). NOT `PPAS.COM` itself: the compiler
   binary is overlay-structured and pollutes the library with
   non-runtime junk functions.
2. **Seed** (`-import` pass, postScript `ppas80_identify.py`):
   creates+names the functions (a vanilla BinaryLoader import of a
   raw .COM has ZERO functions - FidAnalyzer has nothing to hash
   without them); headless saves the files afterwards.
   **Ingest** (one `-process <BASENAME>.COM -noanalysis` invocation
   per source, postScript `ppas80_make_fidb.py`) over the SAVED
   project, calling
   `FidService().createNewLibraryFromPrograms(...)` with
   `FidFilter("z80:LE:16:default", "default", None)` - compiler spec
   has NO wildcard, "default" is what BinaryLoader assigns. The
   builder rebuilds the whole library each run (postScript state is
   not shared), so the last invocation publishes the complete fidb
   via `Files.copy`.
3. **Apply** (fresh `-import` of the target): preScript
   `ppas80_fidb_pre.py` registers the fidb
   (`FidFileManager.addUserFidFile`) and seeds the program origin
   (`addExternalEntryPoint` + `DisassembleCommand(entry,None,True)`)
   - the ONLY two things stock Ghidra cannot know about a headerless
   .COM. Then STOCK analysis (Call-Fixup, Create Function, Subroutine
   References) creates the functions and the STOCK "Function ID"
   analyzer matches them. `ppas80_fidb_post.py` only reports.
   CRITICAL (VERIFIED in `FidAnalyzer.added`/`ApplyFidEntriesCommand`
   source): FID only RELABELS EXISTING functions - it never creates
   any, and a match needs the same function boundaries the library
   was ingested with. Hence registration/entry seeding must be a
   PREscript, and a fully vanilla import (no entry hint) can match
   nothing because no functions exist to hash.

What a match looks like (VERIFIED in `ApplyFidEntriesCommand.java`):
plate comment `Library: PolyPascal-80 V3.10 PPAS-80`, bookmark, and a
SourceType.ANALYSIS label - there is NO `getExternalFunction()` or
`getLibrary()` on Function in 12.2; scan `fn.getComment()`.

Headless/Jython traps hit building this (each cost an iteration):

* `-process` accepts AT MOST one BARE filename (any `/` throws
  "invalid filename specified"; `setRunScriptsNoImport`), the option
  may appear only once per invocation, and the name is matched only
  in the ROOT folder -> pick the folder with the project-name syntax
  `NAME/fidb_src` (AnalyzeHeadless splits args[1] at the first '/';
  ':' is an invalid project character). One headless invocation per
  program.
* `-deleteProject` deletes the project AFTER the run, so a following
  invocation in the same script cannot find it; rm the .rep/.gpr
  up-front instead.
* `folder.getFiles()` omits the current program until headless saves
  it; `DomainFile.getFileID()` is null for unsaved imported files
  (NPE in `Location.hashCode` during ingest) -> `save(monitor)` first.
* `DomainFile.save(TaskMonitor)` only - no (String, boolean) overload.
* `BookmarkManager.setBookmark(addr, type, category, comment)`;
  `ProgramDB` has no `getProgramInformation()` (persist verdict as a
  bookmark + DomainFile property-table entry instead).
* `Listing.getNumInstructions()` takes no args.
* `FidService` has no getInstance(); `MessageLog` has no
  getLogAsString - use `str(log)`.
* FidFile registration is per-JVM in-memory; each headless invocation
  must `addUserFidFile` again. No removal API -> builder uses a unique
  tmp path per pass, publishes via `Files.copy` at the end.

Results (GREEN 2026-12-26; `work/ghidra/fidb_build.json` +
`work/ghidra/<target>_fidb_report.json`): library = **221 functions**
(excluded 352 data/junk) from HEXDUMP+DMDEC. Apply on a FRESH vanilla
HEXDUMP.COM import: stock analysis created 86 functions, the stock
Function ID analyzer matched **10/86** and relabelled them with
vendor runtime names via the plate comment - `ppas_close_file`,
`ppas_read_string`, `ppas_rewrite_text_file`,
`ppas__untyped_reset_`, `ppas__untyped_close_`,
`ppas_set_current_string_from_hl`, `ppas_copy_literal_into_variable`,
`ppas__real_int____returns_real`, `ppas__real_frac____returns_real`,
`ppas_assign_with_embedded_name_literal`. Only 10 (HYPOTHESIS, mechanism
verified in decomp source: hashes cover basic blocks reachable from
entry, so a function whose stock-analysis extent differs from the
ingested one cannot match; not confirmed per-function for the other
76). Ingest ran over identify-created functions, so boundary models
differ between library and consumer. Higher coverage
would need the library ingested from the SAME boundary model the
consumer uses (e.g. ingest directly from identify-named functions,
which is exactly what we do - the gap is on the stock-analysis side
of the demo). Proof of concept for "Ghidra recognises PolyPascal-80"
is met: recognition needs only fidb + entry point, no vendor tables
at apply time. Second target DMDEC.COM (also a library source):
**16/44** stock functions matched (same boundary-model caveat).

Driver trap (cost ~8 iterations, root cause VERIFIED by in-container
`set -x` traces): passing the container script INLINE is untrustworthy
on this host. With `bash -c "long multiline"` the container silently
executed only fragments (EXIT 0, zero output, same string worked when
typed manually); with `bash -s <<EOF` an unquoted heredoc PRESERVES
`\"` as literal backslash-quote, so the build guard became
`[ \"0\" = 0 ]` = false and the whole build stage was skipped without
any error. Final design: the container runs a REAL FILE
`tools/ghidra_fidb_inner.sh` through the bind mount - zero quoting
surface between host and container. (Also: `bash -s`/stdin scripts
need `docker run -i`; without it stdin is EOF and nothing runs.)

## GUI screenshots: Xvfb/XTest stack dead, native macOS stack ready (2026-12-25)

Goal: screenshots of the FID evidence (ppas_* names, plate comment,
Bookmarks) from the real Ghidra GUI. The model driving this has no
image input, so observation is `import`/`screencapture` + OCR
(tesseract in-container, Vision natively).

Docker/Xvfb stack (container `ppasghidra`, scripts
`tools/ghidra_gui_setup_inner.sh` + `tools/ghidra_gui_run_inner.sh`)
is DEAD for input, verified on a pristine Xvfb session with no
window manager ever running: `xev -id <Content window>` received
MotionNotify but **0 ButtonPress** for `xdotool click` at a point
exclusively inside CodeBrowser; `XQueryPointer` reported `window:0`
over mapped windows. Modal dialogs accepted clicks early on, main
windows never did. openbox and picom were both ruled out by
elimination (killed, same behaviour). Do not spend more probes on
XTest input.

Native macOS stack (verified 2026-12-25):
- Same `ghidra_12.2_PUBLIC_20261016.zip` in `work/ghidra-mac/`,
  launched with host OpenJDK 25 via `ghidraRun <project.gpr>:<domain>`.
  Reached "Opening file from command line: /HEXDUMP.COM".
- `tools/mac/click.c` (CoreGraphics `CGEventPost(kCGHIDEventTap)`):
  `move 500 500` -> `pos` reports `500 500`. Accessibility is
  granted for the host chain.
- `tools/mac/ocr.m` (Vision `VNRecognizeTextRequest`, Accurate):
  reads Ghidra dialog text with pixel bounding boxes (top-left
  origin); divide by display scale (Retina 2) for click points.
- Driver: `tools/ghidra_mac_gui.sh {build|launch|shot|click|stop}`
  (launch refuses a second instance).
- Traps hit: (1) `pkill -f "xev -id"` self-kills the parent shell
  (pattern appears in its own command line) - kill by PID only.
  (2) Container-created projects fail on the host with
  `NotOwnerException: Project is owned by root` - file ownership
  is NOT the check; the stored `OWNER` in `*.rep/project.prp`
  is. Fix: `chown -R ravn:staff work/ghidra/projects/` plus
  `VALUE="root"` -> `VALUE="ravn"` in every `project.prp`
  (verified: next launch opens the program).
  (3) Consent state lives in `~/Library/Ghidra/ghidra_12.2_PUBLIC/
  preferences` (`USER_AGREEMENT=ACCEPT`, written after the dialog).
  (4) User scripts: `~/Library/Ghidra/ghidra_12.2_PUBLIC/ghidra_scripts/`.
- Remaining blocker (owner action only): `screencapture` fails with
  "could not create image from display" until **Terminal** gets
  Screen Recording (System Settings -> Privacy & Security ->
  Screen Recording). Clicks and OCR are ready; the moment the grant
  lands, `shot` -> OCR -> `click` through Script Manager on
  `ppas80_gui_view.py` completes the three screenshots.

## Can Ghidra emit Pascal? No (VERIFIED in source 2026-12-26)

The decompiler has exactly one printer class, `PrintC`
(`Ghidra/Features/Decompiler/src/decompile/cpp/printc.hh`); the token
"pascal" appears nowhere in that cpp tree. Output language is fixed at
the C++ core. Pascal reconstruction therefore stays on the
`tools/ppas_decompile.py` track (byte-verified via ppas_procdiff);
Ghidra's C output is a cross-check/analysis aid for hard procs, and a
hypothetical `PrintPascal` backend (fork edit mirroring ~10k lines of
printc) is not worth it since names/types must be re-inserted anyway.

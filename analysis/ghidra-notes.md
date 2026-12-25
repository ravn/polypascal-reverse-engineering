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
- KNOWN LIMITATION (root cause HYPOTHESIS, not confirmed): MAIN@0x1F01
  (and ~17 others) fail with "Bad instruction count exceeded:
  instruction at 0x1fda overlaps instruction at 0x1fd8". The listing
  at 0x1fd8 is a clean CALL stream and the export-side overlap scan
  finds nothing, so the overlap appears to be created by
  decompiler-side re-disassembly of spurious flow blocks: MAIN's body
  contains blocks in the runtime tail (0x1f9b, 0x1fb5-0x2026) from
  misparsed conditional-branch flow. Candidate fixes (not yet tried):
  prune body blocks via reflection `Function.setBody`, or forbid flow
  below EOFR for the program body.

## Demo commands

    tools/ghidra_demo.sh            # HEXDUMP (default)
    tools/ghidra_demo.sh DMDEC
    # outputs: work/ghidra/<name>_identify.json, <name>_decompiled.txt

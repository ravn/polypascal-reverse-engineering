# PolyPascal-80 → Ghidra reverse-engineering project

**Scope:** PolyPascal-80 for Z80 / CP/M-80 (`.COM`).  
**Explicitly out of scope:** PolyPascal-86 / Piccoline / 8086, for now.

This is a research handoff for continuing locally with Claude Code/Claude CLI. It records established facts, hypotheses, open questions, a reproducible workflow, and a suggested repository layout. **Update 2026-12-23:** `org/` now contains real artefacts as received — `PPAS.COM` (PolyPascal-80 V3.10, CP/M Standard Version, 1985), `PPAS.ERM` (Danish error messages), and `PRIMES.PAS` (one source specimen) — hashed and byte-inspected in `PROJECT.md`. There is still no disk image and no generated `.COM` (owner confirms the `PPAS.COM` copy is configured, so the runtime-prefix claim remains untested only because no CP/M-80 environment has run it yet).

## Usage (Decompiling & Round-Trip Testing)

All decompilation and round-trip tools live in `tp3-decompiler/` and run with **Python 3 only** using the built-in Z80/CP/M emulator (`tp3-decompiler/tools/z80cpm.py`) — no Docker or external tools are needed.

- **Decompile a `.COM` file** (auto-detects Turbo Pascal `100`–`301` and PolyPascal-80 V3.10 `ppas310`):
  ```sh
  python3 tp3-decompiler/tpdecomp/main.py samples/generated/HEXDEC.COM [OUT.PAS]
  python3 tp3-decompiler/tpdecomp/main.py -a samples/generated/HEXDEC.COM OUT.PAS  # also writes OUT.ASM (-A: listing only)
  ```
- **Round-trip a single `.COM` file** (decompile -> recompile with the matching compiler -> compare):
  ```sh
  python3 tp3-decompiler/tools/rt2.py samples/generated/HEXDEC.COM [OUT.PAS]
  ```
- **Batch round-trip multiple `.COM` files:**
  ```sh
  python3 tp3-decompiler/tools/batch.py work/program.com samples/generated/*.COM
  ```
- **Run the unified regression suite** (Turbo Pascal `100`/`200`/`300`/`301` + all 10 PolyPascal-80 targets):
  ```sh
  python3 tp3-decompiler/tools/test_all.py
  python3 tp3-decompiler/tools/test_all.py path/to/PROG.COM   # test TP matrix + specific COM file(s)
  ```
- **Compile a quick test with any supported compiler** (`100`, `200`, `201`, `300`, `301`, `ppas310`):
  ```sh
  python3 tp3-decompiler/tools/tpver.py ppas310
  ```

**Notes on PolyPascal-80 (`ppas310`):**
- Sources larger than 25 KB are automatically split via `{$I BODY}` by `tpver.compile_v`.
- Verified baseline: `11/11` Turbo Pascal tests (`100`–`301`, `10/11` byte-identical) and `10/10` PolyPascal-80 `.COM` targets compile cleanly with `0 inline()`.

## Project objective

Develop a practical method to reconstruct Pascal-like source from PolyPascal-80 CP/M binaries, using Ghidra for Z80 disassembly/decompilation and compiler-specific analysis.

The target is *semantic/source-structure reconstruction*, not byte-for-byte recovery of original source. Original identifiers, comments, whitespace, and some syntactic choices are generally unrecoverable without debug/symbol information.

## Known from the project owner

Treat these as user-supplied facts, not independently verified binary findings:

- Target compiler is PolyPascal-80, not the 8086/Piccoline edition.
- Target environment is Z80 and CP/M-80; generated programs are CP/M `.COM` files.
- Compiler is one-pass and performs little optimization.
- Runtime library is copied from the compiler to the beginning of each generated `.COM` file as the first program-generation step.
- Runtime library is byte-identical between compiler and generated programs, and begins at the same addresses.
- User code starts immediately after the runtime library.
- There is a complete working user environment available to the project owner.
- No separate debug information is available; original variable names are lost.

The last two layout statements are strong leads, but verify them against actual files before implementing assumptions in tooling.

## Prior conversation: conclusions and corrections

1. Ghidra can provide Z80 disassembly and a general analysis/decompiler framework, but do not assume it knows PolyPascal/Turbo Pascal Z80 idioms.
2. No verified built-in PolyPascal-80 or Turbo Pascal Z80 source reconstruction support was established.
3. PolyPascal-86/Piccoline is a different 8086 target and is deliberately excluded. It may later be used only as documentary/semantic reference if useful.
4. Earlier assistant messages mentioned possible COMPAS Pascal versions and archive copies. These were leads, not verified evidence that they match the owner's exact PolyPascal-80 distribution. Do not mix them into the target dataset without checking provenance.
5. Earlier assistant messages proposed example runtime routines and memory maps. Those were illustrative only; no addresses, routine names, or byte ranges have yet been established.

## Documentary confirmation

A 1985 PolyPascal manual hosted by RC700.dk explicitly distinguishes PolyPascal-80 (Zilog Z80, CP/M 2.2+) from PolyPascal-86 (8086-family, CP/M-86 family). It states that the distribution diskette's `PPAS.COM` contains the PolyPascal system: runtime library, screen-oriented editor, and Pascal compiler. This confirms that the target has a combined environment executable; it does not by itself establish the exact byte offsets or runtime boundary. See `SOURCES.md`.

## First milestone

Build a binary comparison and segmentation tool that:

1. Accepts the original compiler executable (expected to be `PPAS.COM`, filename to verify).
2. Accepts one or more compiler-generated `.COM` programs.
3. Compares their leading bytes against the compiler image.
4. Reports the longest exact common prefix, candidate runtime length, first mismatch, and hashes.
5. Does **not** silently assume the longest common prefix is the runtime boundary: compiler and program may share other code/data, and generated header/initialization bytes may complicate the interpretation.
6. Emits a machine-readable JSON report and an annotated hex summary.

Only after confirming the boundary on several trivial programs should the project define a stable runtime signature.

## Recommended experimental method

Create minimal Pascal source specimens, changing one feature at a time. Preserve every source, compiler output, compiler version, command line, and hash.

Suggested progression:

- Empty program / minimal `BEGIN END`.
- One global `INTEGER`, `BYTE`, `BOOLEAN`, `CHAR`.
- Assignment of literal and variable.
- Addition, subtraction, multiplication, division, comparisons.
- Nested arithmetic to reveal precedence and evaluation order.
- IF / THEN / ELSE.
- WHILE, REPEAT / UNTIL, FOR.
- Procedures and functions with zero, one, and multiple parameters.
- Value vs VAR parameters, if supported.
- Local variables and nested procedures, if supported.
- Arrays, strings, records, pointers, sets, file I/O, only if language supports them.

For each specimen:
- Keep a baseline and change exactly one construct.
- Compare generated code and record byte offsets and absolute CP/M load addresses.
- Distinguish runtime calls from inline code.
- Repeat compilation to test deterministic output.
- Vary identifier lengths/names to discover whether names affect output.
- Vary constants to identify immediate operands and relocation/address fields.
- Avoid relying solely on raw byte signatures; use instruction-aware patterns and control-flow context.

## Ghidra strategy

Use Ghidra as the processor/disassembly and general analysis platform, with a separate PolyPascal-specific layer.

Suggested layers:

1. **Load model:** determine correct CP/M `.COM` load address and entry assumptions. A conventional CP/M transient program is loaded at `0100h`, but verify the specific execution environment and any wrapper/loader.
2. **Runtime identification:** mark confirmed runtime routines and data; apply names, comments, and function boundaries.
3. **ABI/calling convention:** experimentally determine stack use, register preservation, parameter passing, return values, local-variable layout, and procedure prologue/epilogue.
4. **Instruction patterns:** recognize compiler idioms for expressions, assignments, branches, loops, array access, and calls.
5. **Semantic reconstruction:** convert recognized instruction/P-code regions into higher-level constructs or annotations.
6. **Source-like output:** produce Pascal-like pseudocode with synthetic names (`G_0001`, `L_0002`, `ARG_0001`) and confidence markers.

Do not start by writing a new Z80 processor module. First check the installed Ghidra release's Z80 language support and test a tiny COM file. Ghidra processor support, compiler specifications, and decompiler behavior vary by release.

## Critical technical cautions

- A `.COM` file is a flat image, not a self-describing executable format. Load address, entry point, memory layout, and CP/M environment matter.
- A common prefix is evidence, not proof, of a runtime boundary.
- Byte-identical runtime code at fixed addresses would make matching much easier, but address-dependent references and per-program patches must be checked.
- The compiler itself may contain the same runtime bytes for reasons unrelated to the generated program layout; compare multiple outputs.
- One-pass compilation and low optimization improve the odds of stable code-generation fingerprints, but do not guarantee one unique machine-code pattern per source construct.
- Different source forms can compile identically; some constructs may be indistinguishable after compilation.
- Ghidra's decompiler may struggle with Z80 register/stack idioms even when disassembly is correct. Custom annotations and analysis may be needed.
- Never label an inferred source construct as certain unless the evidence supports it.

## Evidence labels

Use these labels in notes and generated reports:

- **CONFIRMED-BY-OWNER:** stated by the project owner, not yet checked against files.
- **VERIFIED-BINARY:** directly confirmed by byte analysis of supplied binaries.
- **DOCUMENTED:** supported by an identified manual or archive record.
- **HYPOTHESIS:** plausible but untested.
- **ILLUSTRATIVE:** an example only, not a claim about actual PolyPascal output.

## Initial success criteria

Milestone 1 is complete when:
- Original distribution provenance is recorded.
- PPAS.COM (or the correct compiler filename) is extracted and hashed.
- At least three generated `.COM` files are available: empty/minimal, arithmetic, and control flow.
- The leading runtime region is verified across all samples.
- The runtime boundary is established from more than one line of evidence.
- A first runtime/function map is documented.

Milestone 2 is complete when:
- Calling convention and basic data types are understood.
- At least 10 common source constructs have repeatable compiler fingerprints.
- A Ghidra script can identify runtime routines and annotate a sample program.

## Suggested repository structure

```text
polypascal80-ghidra/
  README.md
  PROJECT_NOTES.md
  SOURCES.md
  TODO.md
  samples/
    original-disks/       # user-provided disk images; keep originals read-only
    extracted/            # extracted files; record provenance
    generated/            # controlled test COM files
    source/               # minimal Pascal test programs
  hashes/
  analysis/
    runtime-map.md
    abi.md
    patterns.md
    ghidra-notes.md
  tools/
    compare_prefix.py
  ghidra/
    scripts/
  docs/
```

## Local workflow

1. Install Python 3 and Ghidra locally.
2. Copy the original disk image into `samples/original-disks/`; never modify the original.
3. Extract files with a tool appropriate to the image format (IMD, raw, etc.).
4. Record SHA-256 hashes and exact filenames.
5. Identify the compiler executable and copy it to `samples/extracted/`.
6. Compile the minimal test corpus inside the original CP/M environment/emulator.
7. Run `python tools/compare_prefix.py compiler.com sample1.com sample2.com`.
8. Open generated `.COM` images in Ghidra with a verified Z80/CP-M load model.

See `PROJECT_NOTES.md`, `SOURCES.md`, and `TODO.md` before making architectural decisions.

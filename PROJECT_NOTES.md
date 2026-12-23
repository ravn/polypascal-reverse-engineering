# Project notes and technical model

## Goal

Recover as much of the source-level structure as possible from PolyPascal-80 Z80/CP/M-80 binaries, without debug information.

## Working model

The compiler is believed to emit a fixed runtime image first, then append generated user code. The owner reports the runtime bytes are identical and at identical addresses in the compiler and generated COM files. This is the central hypothesis to validate with files.

If verified, the runtime image gives:
- Stable signatures for known library routines.
- Fixed anchors for code/data references.
- A way to exclude runtime from user-code analysis.
- A route to infer ABI details from runtime call sites and implementations.

## Important distinction: compiler binary vs generated COM

Do not assume the runtime's location in PPAS.COM automatically defines the exact runtime length in every output. Establish:
- Whether the runtime is a contiguous prefix.
- Whether any compiler-only bytes precede/follow it.
- Whether generated programs include all runtime routines or only a fixed subset.
- Whether any runtime bytes are patched per program.
- Whether the compiler's own code follows the runtime in PPAS.COM.
- Whether generated code starts exactly at `load_address + runtime_length`.

## Runtime comparison method

For each candidate image:
- Compute exact common-prefix length.
- List all mismatch offsets.
- Search for runtime subranges elsewhere if the prefix differs.
- Compare instruction-aligned regions, not only raw bytes.
- Record SHA-256 for each complete file and extracted region.

A common prefix can be misleading if files share a loader or fixed header. Confirm with at least three independently generated programs and known source changes.

## CP/M-80 loading

A conventional CP/M `.COM` transient program is loaded at `0100h`. For Ghidra, ensure the image is mapped at the correct address and that the CP/M entry/termination conventions are understood. `0000h` and `0005h` are commonly used CP/M system entry points; do not treat them as ordinary program-owned code without context.

## Source reconstruction limits

Potentially recoverable:
- Types and widths, often.
- Global/local storage and stack offsets, often.
- Expressions and evaluation order, often.
- Calls and parameter counts/conventions, often.
- Branches and loops, often.
- Array indexing and record offsets, with enough type/layout evidence.

Generally not recoverable:
- Original variable and procedure names.
- Comments and formatting.
- Exact original syntactic form when multiple source forms compile identically.
- Compile-time distinctions erased by code generation.

## Pattern database design

Prefer instruction-aware patterns with masks for:
- Absolute addresses.
- Immediate constants.
- Relocatable/call targets.
- Register allocation variations.

Each pattern entry should contain:
- Pattern ID.
- Source specimen and compiler version.
- Raw bytes and disassembly.
- Masked bytes.
- Preconditions/context.
- Observed output semantics.
- Confidence and known ambiguities.
- Ghidra annotation/action.

Do not encode a single byte sequence as a universal rule until tested against multiple contexts.

## Proposed Ghidra annotations

- `PP_RT_*`: confirmed runtime routine.
- `PP_USER_*`: user-generated procedure/function.
- `PP_G_*`: inferred global.
- `PP_L_*`: inferred local.
- `PP_ARG_*`: inferred parameter.
- `PP_TMP_*`: compiler temporary.
- Comments should include evidence label and pattern ID.

## Open architecture choice

Start with Ghidra scripts (Python/Jython or Java depending on the installed Ghidra version) rather than immediately building a full extension. A script can:
- Define functions at confirmed runtime addresses.
- Apply labels/comments.
- Search for byte signatures.
- Export disassembly and references.
- Produce JSON/CSV for external analysis.

Move to an Analyzer or Java extension only after patterns stabilize.

# Decompiler prototype (PRIMES milestone)

Goal (owner, 2026-12-23): Ghidra should be able to reconstruct
the original demo programs in structure (variable names are
lost). First milestone: PRIMES.

`tools/ppas_decompile.py` disassembles `work/<name>.memcode.bin`
with z80dasm, recognizes the VERIFIED-BINARY codegen idioms and
emits structured Pascal-like source with slot-placeholder names
(`v_FCF6`, `a_C25B`). Recognized so far: stub, FOR TO/DOWNTO
(incl. guard re-check tail), IF/WHILE (comparison + `BIT 0,L` +
`JP Z`; WHILE detected by a backward jump to the condition),
assignments (integer +/-, array byte load/store with lower-bound
`DEC` count), write/writeln with width (both CALL-first and
preloaded-value forms).

Verification (VERIFIED-BINARY): `samples/source/PRDEC.PAS` (the
decompiled output, CRLF) recompiles to 273 bytes — the same
size as PRIMES — and a normalized instruction-stream diff
(hex immediates folded to `X`) shows **133/133 instructions
identical, 0 diffs**. Structure, not just pattern labels, is
correct.

Next: QSORT (procedures, recursion, VAR array parameters,
integer array indexing, random, string literals in write).

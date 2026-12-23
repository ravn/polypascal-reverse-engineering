# PolyPascal-80 ABI notes

Scope: **CP/M-80 / Z80 only.** PolyPascal-86, MS-DOS, Business and
8087 material in the manual is out of scope and was not used.

Status: DOCUMENTED from manual SW1402 (PolyPascal 3.11, ch. 23.4,
pp. 158-161; ch. 15; ch. 24.2) — **not yet verified against
generated `.COM` files**. The supplied binary is V3.10; confirm
every item against real specimens before trusting it. Ghidra's
default Z80 compiler specification must not be assumed to match.

## Calling convention (DOCUMENTED)

- Parameters on the Z80 stack. Caller PUSHes; **callee POPs** at
  entry. Return address on top at entry; parameters below it (higher
  addresses). External routines POP their own parameters.
- `VAR` parameter: one 16-bit word = address of the actual.
- Value parameters: scalars as 16-bit words (MSB zero if byte-sized);
  `real` as three words (POP HL, DE, BC -> L=exponent, H..B =
  mantissa bytes 5..1); strings length byte at SP, chars SP+1..SP+n;
  sets always 32 bytes on the stack (compressed only in storage);
  pointers as one 16-bit word; arrays/records passed as an address
  word only (nothing PUSHed).
- Function results: scalars (except `real`) in HL (L=value, H=0 if
  byte-sized); `real` in BC, DE, HL (B..H mantissa, L exponent);
  strings on top of the stack; pointers in HL.

## Register usage (DOCUMENTED, ch. 25.2, p. 171)

Scalar operations: AF, BC, DE, HL only. Other operations also IX,
IY. `real` operations additionally use the alternate register bank.
Interrupt procedures must therefore save AF/BC/DE/HL for integer
work, plus IX/IY/alternates when needed, and end with EI or RETI.

## Static allocation (DOCUMENTED, ch. 23 intro, p. 147)

All variables, main-program and subprogram, are statically allocated
from the top of memory downwards at fixed addresses for the whole
run. No stack frames for locals — a major difference from
PolyPascal-86. Local-variable "offsets" are absolute addresses.

## Recursion and `{$A}` (DOCUMENTED, ch. 15.7, pp. 112-113)

Default `{$A-}`: recursive-capable code. `{$A+}`: absolute code,
faster/more compact, no direct or indirect recursion allowed.
Recursion uses the procedure stack (BOFR-BOFS, via `rptr`); the
whole work area is copied down on entry and restored before return
(ch. 24.2, p. 166). `{$K}` stack-overflow checks do not apply to
PolyPascal-80.

## Heap (DOCUMENTED, ch. 14; ch. 24.2)

`hptr` grows upward from EOFP; `new` allocates, `mark`/`release`
save and restore `hptr` (stack-like, whole-tail free only).
`allocate(p, n)` reserves n bytes. `memavail` returns free bytes
(or negative with true value `65536.0 - memavail` if > 32767).
Invariant `hptr < rptr < sptr` must hold; checked on `new` and
recursive calls only.

## `CODE`, `EXTERNAL`, system calls (DOCUMENTED)

- `CODE`: any registers allowed, but SP must be unchanged on exit.
- `EXTERNAL` (PolyPascal-80): integer address constant, e.g.
  `EXTERNAL $F000`; call convention identical to ordinary routines.
- `bdos(f,p)`: f->C, p->DE, `CALL 5`; function form returns HL.
  `bios(f,p)`: address = (word at 1) + 3*f, p->BC; `bdosb`/`biosb`
  return A.
- User I/O drivers (`const`, `conin`, ... `usrin`) are replaced via
  `csaddr`...`uiaddr` and must be `{$U-}` / `{$A+}`.

## To verify against binaries

- Actual prologue/epilogue byte sequences (POP order, register
  choice for parameters of each type).
- Whether `{$A-}` subprograms use IX/IY as frame pointers or
  absolute addressing.
- FOR-loop stack usage (2 bytes, DOCUMENTED — find the pattern).
- `RST 38H` Ctrl-C checks in `{$U+}` code; none in `{$U-}`.

# PolyPascal-80 code generation model

Generative model derived from PRIMES, QSORT and CALC binaries
(VERIFIED-BINARY unless marked). This is the basis for the
decompiler's design: each decompiler decision below follows
from one principle, not from a per-program patch.

## 1. One pass, declaration-driven allocation

The compiler is one-pass: an identifier is usable only after
its declaration, and its storage is fixed at declaration
time. Storage is allocated from the data-area bottom upward
in reverse declaration order, so declaration order is
descending address - for globals, work areas, parameters and
locals alike (verified in all three programs).

Consequences for the decompiler:

- Parse in code order; emit in descending address order.
  Emission order then reproduces the original declaration
  order, and recompilation allocates identically.
- Slot addresses are the only reliable identity. Names come
  from a SYM file when available; otherwise `v_<ADDR>` /
  `a_<ADDR>` placeholders. Types are inferred from the
  instruction shapes that touch the slot (see 4), never from
  a name.
- A nested procedure must be declared before any call to
  it, but its body may be written later. Declarations
  therefore precede bodies in the output.

## 2. Code layout

Stub, then a `JP` over the definitions to the main body,
then procedure bodies, then the main body. Calls to
procedures defined after the call site go through a 3-byte
trampoline (`JP <entry>`) placed just past the stub;
calls to already-defined procedures use the entry directly.
The decompiler registers both forms and aliases trampolines
to the real procedure.

## 3. One expression discipline

All binary operators share one shape: evaluate the left
operand, `PUSH` it, evaluate the right operand into the
accumulator, `POP` the left into a second register pair,
apply the operator. Integers use HL/DE; reals use the main
bank (HL = exponent, DE:BC = mantissa), `PUSH BC; PUSH DE;
PUSH HL`, then `EXX; POP HL; POP DE; POP BC; CALL <op>`.
Conditions leave a boolean in bit 0 of L, tested with
`BIT 0,L; JP Z,<next>`. `AND` of two conditions is
`PUSH HL` between them, then `POP DE; LD A,L; AND E`.

This single discipline is why expression parsing is a
recursive descent over operand/operator shapes, and why a
comparison inside an `IF` is indistinguishable from one in
an assignment until the `BIT 0,L` test is seen.

## 4. Types have exactly one load/store shape

- real: `LD HL,addr; CALL 0056Bh` / `EXX; LD HL,addr;
  CALL 00610h`.
- integer/word: `LD HL,(addr)` / `LD (addr),HL`.
- char/byte/boolean: `LD HL,(addr); LD H,0` /
  `LD A,L; LD (addr),A`.
- string: `LD HL,addr; CALL 00579h` sets the current
  string; element access is relative to it.
- array element: base `PUSH HL`, index, lower-bound `DEC`s,
  scale, `POP DE; ADD HL,DE`.
- VAR pointer: the slot is loaded and dereferenced
  (`LD HL,(slot)` followed by `CALL 00579h`/`00610h`,
  `LD (HL),E`, or an array address through the pointer).

Type and VAR-ness are therefore decided at the parse site
that produces the evidence, and recorded once. Whole-file
scans for local evidence are wrong: `LD HL,(slot); PUSH HL`
occurs for value-parameter argument pushes too, so only the
dereferencing shapes count.

## 5. Statements are fixed templates

`IF`/`WHILE`: condition, `BIT 0,L`, `JP Z` (WHILE ends
with an unconditional backward `JP` to the condition).
`REPEAT/UNTIL`: body, then the UNTIL condition with a
backward `JP Z` to the body start. `FOR`: setup call
(`006A5h`/`006B5h`), `LD A,D; OR E; JP Z` guard, body,
tail jumping back to the guard (never to the body start).
`CASE`: subtractive chain, `LD DE,<absolute constant>;
OR A; SBC HL,DE; JP NZ`, with `ADD HL,DE` restoring HL
after each body. `write`/`writeln`/`read`: fixed
prologue/epilogue calls; embedded string literals live in
the code stream as a length byte plus characters, which
desyncs linear disassembly - decode from raw bytes and
re-disassemble the tail.

## 6. Detached nested procedure bodies (HYPOTHESIS)

`BEGIN {name}` is a plain comment (CONFIRMED-BY-OWNER);
binding is positional. The detached form is not in the
documented grammar: manual Appendix E (PDF p. 244) gives
only `<procedure declaration> ::= <procedure heading>
<block> ;` - the header + VAR, `BEGIN` later form is an
undocumented compiler extension, which is why its binding
behaviour is incidental rather than specified. Nested
procedures are local to
their parent (they read parent locals, e.g. CALC's
`expr`/`pos`/`ch`/`x`), so the parent's body is the only
caller outside the nested set. Declarations precede all
bodies because the compiler is one-pass: a `CALL` is
generated when a body is compiled, so the callee must be
declared by then. Body-to-body calls need only the
declaration, not the body (verified: E15, a's body calls
b written before b's body).

Parent-body visibility rule, fitted to 22 experiments
(E1-E15, TK-TQ6, CALC, CALCDEC) but mechanism unknown:

- The first-declared nested procedure is always callable
  from the parent's body.
- If the first-declared nested procedure has an inline
  body, all nested procedures are callable from the
  parent's body.
- If the first-declared nested procedure's body is
  detached, only the first-declared one is callable from
  the parent's body.

An earlier "LIFO single slot" explanation is refuted by
E15 and by the first-declared-inline cases. The rule
distinguishes declaration order from code order (E7/E8:
first-declared is the detached one; calling the
inline-bodied second-declared one fails).

The decompiler therefore emits the first-declared nested
procedure inline, the remaining declarations in descending
base address, the remaining bodies in ascending entry
address, and the parent's body last. This is proven only
for CALC-shaped programs (one nested set, parent calls
first-declared and others); a parent calling a middle
nested procedure with a detached first-declared procedure
would fail under the rule, so the fallback is all-inline
in entry order (correct code, flipped allocation, still
diff-clean modulo addresses).

## 7. Verification oracle

A decompiled program is correct when it recompiles and the
normalized instruction-stream diff against the original is
0 diffs (hex immediates folded; resync at string-literal
regions, which desync linear disassembly). Byte-size and
data-area range must also match. PRIMES 133/133, QSORT
356/356, CALC 8/8 procedures (see `analysis/decompiler.md`).

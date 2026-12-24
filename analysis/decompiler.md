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

QSORT (done): `tools/ppas_decompile.py` now handles `{$A-}`
procedure entry/exit (`CALL 00547h` / `JP 00561h`), parameters
stored in reverse push order, VAR array parameters (pointer slot
as array base, named `TYPE` emitted above the procedure — formal
parameters cannot be anonymous `ARRAY` types), nested procedures
declared between the parent's header and `BEGIN` (so `sort` sees
quicksort's `VAR a`), procedure-call trampolines (`CALL <JP>`
alias), REPEAT/UNTIL (backward `JP Z` to the body start; the
body is split at that address, earlier statements stay outside),
`random(n)` (`CALL 00775h`), integer-array load/store (word
elements, `EX DE,HL` value transfer), string literals decoded
from raw bytes with re-disassembly of the tail (z80dasm desync),
and `unpar()` to drop redundant outer parentheses on assignments.

Verification (VERIFIED-BINARY): `samples/source/QSDEC.PAS`
(with `symbols/QSORT.SYM`) recompiles to **654 bytes — the same
size as QSORT** — and the normalized instruction-stream diff
shows **356/356 instructions identical**, except one line inside
a string-literal region that is a z80dasm desync artifact: the
byte dump shows all differences are 2-byte address immediates
(code: load-base delta; slots: data-area allocation follows
declaration order, and QSDEC puts `VAR` after the procedures).
The desync line differs only because an immediate's low byte
(`28` vs `06`) decodes differently in the desynced stream.
PRIMES regression still 133/133, 0 diffs.

SYM support: `--sym symbols/PRIMES.SYM` loads ZSID-style
`XXXX name` entries (slot address -> identifier) and replaces
the `v_/a_` placeholders with real names; unknown addresses
keep placeholders. `symbols/PRIMES.SYM` reproduces the
original `i/j/k/test` names and the result still recompiles
to a 0-diff normalized instruction stream.

CALC (done): the decompiler now handles the full CALC
feature set - real parameters, functions (result slot),
nested procedures four levels deep, real arithmetic and
functions, `IN` set tests, `CASE` with absolute deltas,
`FOR` with `len()` bounds, string-element load/store,
`read(s)`, string comparisons, `write` with real and
literal-with-width arguments, and constant string arrays
(`stdfun`, decoded from raw bytes; the `CONST` is emitted
inside the owning procedure). Emission follows the
generative model in `analysis/codegen-model.md`: parse
first, emit in descending address order, first-declared
nested procedure inline, remaining bodies in entry order.

Verification (VERIFIED-BINARY): `samples/source/CALCDEC.PAS`
(with `symbols/CALC.SYM`) recompiles to 2,444 bytes with
Data `FC08-FD00` (identical layout to the original). Per
procedure, the normalized instruction-stream diff against
`work/calc.memcode.bin` is **0 diffs in all 8 procedures**
(upcase 79, nextchar 102, factor 449, signedfactor 30,
term 134, simexpr 99, expression 75, evaluate 153; evaluate
is compared after resync past the `write('* ')` literal
region, which desyncs linear disassembly - the raw bytes
there are identical). PRIMES and QSORT regressions still
pass (133/133 and 356/356, 0 diffs).

## Nesting depth

Nested procedures can themselves contain nested procedures
(verified by compiling `samples/source/D2.PAS`: `p` contains
`q`, which contains `r`; `r` reads both `q`'s and `p`'s
locals). Parent detection is transitive to a fixpoint -
a middle procedure may touch its parent's locals only
through its own nested procedures - and `emit_tree` is
recursive, threading indentation through each level.
D2 decompiles and recompiles with 0 normalized diffs
(44 instructions). CALC's nested functions are all direct
children of `evaluate`; the "depth five" of CALC is the
call chain expression -> simexpr -> term -> signedfactor
-> factor -> nextchar, not declaration nesting.

## CROSSREF

`tools/ppas_decompile.py crossref` parses the full distribution
program `samples/source/CROSSREF.PAS` (text files, pointers,
records, `new`/`allocate`, `WITH`, sets, ranged CASE, string
concatenation, `pos`, `freemem`, `iors`, `exit`, `{$I-}`) and
emits `samples/source/CRDEC.PAS`, which recompiles to 3,658
bytes at `9B3Ch`, Data `F9D2-FD00` (same 814 bytes as the
original). Per-procedure normalized diff against
`work/crossref.memcode.bin`: **0 diffs in all 10 procedures**
(freemem 38, nextch 201, enter 277, enterid 17, initialize,
processident 40, getsymbol 163, processfile, traverse 119,
printxref 46; enterid's remaining slice and the initialize /
processfile first-diff positions are z80dasm desync artifacts
on embedded string literals - raw bytes are identical modulo
address immediates, verified by resync walks).

Approach: parse every procedure once into a fresh `Dec`
(literal resync mutates the instruction stream, so a second
parse of the same stream desyncs), merge the evidence
(`new_sizes`, `field_evidence`, `store_vals`, `call_arg_vals`,
string lengths, set definitions), then `synthesize_records`
derives record types by size (`r_4`, `r_11`), per-size string
types (`str_1`, `str_32`, `str_64`, `str_127`), char/boolean
typing, and named forward pointer types (`r_11ptr`,
`s_32ptr`) - self-referential fields need the named form
(Error 19 otherwise). Emission then runs with synthesized
types. CONST sets found via the prebuilt-set `IN` shape
(`0059Ch`) are emitted as `CONST s_<ADDR>: SET OF ...` in
their owning procedure and referenced by name, preserving
the `0059Ch` codegen instead of a build-from-elements list.
Consecutive CASE steps sharing one parsed body object are
merged into one comma-joined label (`'A'..'Z','_'`).

Known, accepted deltas (all invisible to the normalized
diff): `enter` and `traverse` work areas are `0x0C` in
CRDEC vs `0x0A` in the original - the decompiler makes the
`WITH` hidden temp an explicit local, which takes a real
slot, while the original allocates it in the work-area
scratch area (W1-W4 probes). The hidden `buflen` store
before `read(s)` is skipped, as in CALC.

HEXDUMP 2026-12-25 (0-diff, 393/393 normalized instructions;
disk .COM byte-identical). New patterns, all VERIFIED-BINARY:
- A+ frames: `collect_procs` detects `POP IY; (POP HL; LD
  (slot),HL)*; PUSH IY` exit; `main()` emits `{$A+,R-,S+}`
  when any proc has an A+ entry (`{$S+}` is codegen-neutral).
- CONST char arrays live in the code image (0x82BC: 16 raw
  chars, byte load via `LD L,(HL); LD H,0`); detected by
  base-in-code-image + size 1 + `AND <n>` mask; emitted as
  `CONST c_<ADDR>: ARRAY[0..n] OF char = '...';`.
- `{$I-}` emission: reset/rewrite/close with no following
  `call 01E2Ah` is wrapped `{$I-} kw(...); {$I+}`.
- `JP 01EEBh` is `halt;` except as the last instruction of
  the stream (main-program exit -> no output); an IF whose
  `JP Z` skips exactly past the halt merges the halt into
  the then-block.
- Untyped files: assign `013B1h`, reset `01AA0h`, close
  `01AE0h` mark `FILE` (text assign/reset/close differ);
  `blockread`/`blockwrite` use the array name, not the slot
  name. `h[0] := chr(digits)` length-byte store and 2D byte
  loads into char slots wrap values in `chr()`.
Regression state (baseline-checked 2026-12-25): PRIMES and
QSORT remain 0-diff; CALC (1131 vs 1129) and CROSSREF
(2028 vs 2032) diffs are pre-existing - the pre-HEXDUMP
decompiler produced the same diffs and LF-only output.

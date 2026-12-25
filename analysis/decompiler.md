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

ADDKEY (AKHOST) 2026-12-25 (per-procedure 23/26 clean; remaining
hunks semantically identical, see distribution-validation.md).
New patterns, all VERIFIED-BINARY: general call-arg parsing
(`_push_is_call_arg` depth scan, `_collect_call`); bare nested
procs (no `pop iy` prologue, e.g. `insert` at 0x91F5); LDIR record
copies (`e[i] := e[i-1]`, `e[8] := te`, computed/push/imm index
forms); byte field-0 loads/stores (`n^.ne`); `WITH pe DO` pointer
aliasing (`ptr(addr(...))` store + `rec_var_fields` evidence so
record-var field lists survive the alias window); VAR-scalar
`^`-strip across all procs; body-scan locals from any proc's work
area; record-array element `.f0` loads; VAR call arguments must be
passed as direct variables or field chains through a `^` pointer
(assigned function calls only).

DELKEY (DELHOST) 2026-12-25 (per-procedure 24/27 clean; remaining
hunks are documented idiom divergences, see
distribution-validation.md). New patterns, all VERIFIED-BINARY:
- Nested proc bodies emit in call-graph topological order, all
  inline: PolyPascal-80 generates code in encounter order, so a
  deferred `BEGIN {name}` body binds unpredictably (probes
  T505-T518: multiple detached bodies all bind to the first
  bodiless declaration). Declaration headers alone reserve no
  code.
- A lone `dec hl` after an index load is the 1-based
  lower-bound adjustment, NOT a source `-1`; genuine `e[i-1]`
  is PUSH/SBC then DEC. Rendering `(idx - 1)` for the lone DEC
  double-counts and recompiles to `(idx - 2) * stride`.
- Element-field evidence keyed by stride (`elem_field_evidence`)
  so `ARRAY[1..n] OF r_30` elements get typed fields (`f0`/`f2`
  integer, `f4` byte array) without a WITH-alias path.
- `RECORD AT` alias locals for `local := param^` (p_retn/p_updn):
  `r_N AT param`, assignment dropped, `^` stripped from uses.
- A- frame procs emit `ld bc,<locals size>` before `ret`; the
  decompiler normalizes to A+ frames and drops it.

DATMAN (DMHOST) 2026-12-25 (per-procedure 22/23 clean; 2 hunks in
`iocheck` 0x7C54 are decoder artefacts, see below). New patterns,
all VERIFIED-BINARY:
- `{$I-}` detection: write/file-op calls present + zero
  `call 01E2Ah` => header `{$A+,C-,R-,V-,I-}` (the `{$S+}` emit
  is codegen-neutral in A+ frames).
- A+ procs exit with bare `RET` (no `PUSH IY`); entry params
  popped in reverse declaration order, byte params via
  `POP HL; LD A,L; LD (slot),A`, string params via prologue
  `LD B,maxlen; LD HL,slot; CALL 00621h` interleaved with pops.
- AT-aliases of pointer params: `VAR <name>: r_N` records give
  `ld hl,(slot)` bases; pointer params give immediate slot
  addresses. Byte field 0 via pushed base (`LD HL,(ptr); PUSH HL;
  LD HL,0; POP DE; ADD HL,DE`) emits an untyped `VAR` + local
  `ARRAY[0..maxint] OF byte AT <name>`; `a[0] > n` / `a[0] := n`
  (not `ord`/`chr`) matches the host codegen.
- Pointer-to-pointer: `VAR np: p_nodrcp` with `r_489pp = ^r_489ptr`.
- Variant records: a record with a `FILE OF byte` field at offset
  0 (0xB0 bytes) and other fields inside that span emits
  `CASE integer OF 0: (file + offsets >= filesize) 1: (offsets
  inside span) END;` — exactly ONE `END;` closes both CASE and
  RECORD (two ENDs -> Error 91). Boolean fields are 1 byte, not 2.
- The unreachable dead loop after `usedrecs`'s `ret` (0x80A1)
  is dropped: no call/jp/jr targets it.
- Per-procedure diff pairing must use content similarity (greedy
  `SequenceMatcher` on normalized streams): nested proc bodies
  emit before their parent's, so declaration order != binary
  order.
Regression state (2026-12-25): PRIMES, QSORT, HEXDUMP all still
decompile to the committed output byte-for-byte.

NPFKEY milestone (2026-12-25): `NPFHOST` -> `NPFDEC.PAS`
recompiles to 13056 B; per-procedure diff 21/28 clean. New
codegen patterns: array address through a record-pointer field
(`LD DE,off; ADD HL,DE; PUSH HL; <index>; [DEC]; LD DE,stride;
CALL 00734h; POP DE; ADD HL,DE`), low-byte AND/OR combines,
string copy into a record field without PUSH (`CALL 00579h;
LD B,maxlen; LD HL,(src); CALL 00621h`), string equality
(`CALL 006cch`), valcond combines, pointer-valued WITH-alias
slots (`LD HL,(target); LD (alias),HL` then accesses through
the alias render through the target). `byte` is an integer
subrange: only `char` needs ord/chr wraps. NOT binds to the
first operand only in AND/OR combines. str_lens propagates
through call sites (param <-> bare-name arg).

INSTALL milestone (2026-12-25, PARTIAL — hybrid pivot):
`tools/ppas_decompile.py` gained segment-splitter (islands
between `RET`/`JP` with separate label spaces), `fill(a,n,v)`
and untyped/typed `seek` statement parsers (01DB2h/01A05h/
01B69h), paramless value-call recognition gated `>= 0x1F01`
(the 0056Bh/BYTECHAR range is runtime-helper territory — an
unguarded value-call guess there silently destroyed a 5400-
line run), DIV/MOD/MUL write-arg forms, concat + literal
compare forms, push-arg store `v_XXXX := <expr>;` +
runtime-helper comment fallback, and **tolerant emit**: every
proc body parses in its own try/except and a failing proc
emits `(* DECOMPILE FAIL at ADDR: reason *)` instead of
aborting the run. Enumeration via `tools/ppas_enum.py
install2` (new harness trio: enum / trace / dump, see
PROJECT.md Tooling): 50 procs collected, **30 OK / 12 FAIL**
— metric unmoved across rounds 2-4 at proc level, so per the
anti-loop rule the decompiler is FROZEN for INSTALL and the
12 residual procs are hand-authored verbatim from
`org/INSTALL.PAS`/`org/INSTCRT.PAS` (which compiles
byte-exact to `work/install.com`, sha256 `2d50eca7...` —
verbatim bodies are a 0-diff guarantee). The 6 residual
families and the full proc->org handoff map:
`analysis/reconstruction-plan.md` s5. Method lesson: the
126-char PPAS line cap (PROJECT.md gotchas) bites drafts
directly — long `WRITELN` strings must be pre-wrapped at
generation or repair time.

## DATABASE (`dbsw`, 2026-12-26)

`tools/ppas_enum.py dbsw`: **32 OK / 18 FAIL** (56 procs
collected). Reference: `tools/ppas_mem DBSW` (wrapper
`{$I DBSBODY}`; single-file `DBS.PAS` overflows `C` with
Error 70 at line 315). Memcode 16,796 B at 0x7BB2
(mem layout = COM layout + 0x5EB1). Draft generated by
`tools/ppas_decompile.py dbsw` (1,096 lines) needed three
crash guards before it completed: (1) bounds check on the
literal read in `parse_statement` (`self.raw[off]` ran past
EOF), (2) `IndexError` added to both tolerant handlers
(`emit_tree` and the pre-parse loop), (3) main-body parse
wrapped in try/except emitting
`(* DECOMPILE FAIL in main body *)`. Draft produced 15 FAIL
markers; `collect_procs` also misses two real entries
(makefile 0x7C6D, initindex 0x7F53 — no `pop iy` head) and
treats the 6 continuation-tail fragments (see
`analysis/database-procedures.md`) as procs.

Gains kept (all metric-neutral at proc level, 32/18 unmoved):
- `collect_procs` target check: a no-`pop iy` `{$A-}` entry
  must be a `call`/`jp` target — statement-level
  `ld bc; ld hl; call 00547h` (work-area save, e.g. in a
  `writeln` of a string variable) matches the prologue
  pattern but is not an entry.
- gotoxy idiom in `parse_statement`: `ld hl,y; push hl;
  ld hl,x; call 01de1h` -> `gotoxy(x, y)` (y pushed first,
  x in HL). Errors moved deeper inside the affected procs
  (A6D7/A71F/A866) but the headline count did not move, so
  per the anti-loop rule decompiler work stopped and the
  remaining FAILs were resolved by the DBDEC rename pin
  (see `analysis/reconstruction-plan.md` s6).

All 18 FAIL sites (enumerated, one pass): 942D, 95E3, 9E91,
A0EE, AFBC = TypeError NoneType len(); A191 "expected
store/test, got exx"; A1F4 "expected ld, got pop hl"; A26A
"expected pop de, got push hl"; A2DD "bad primary
ld bc,00008h"; A6D7/A71F/A866/ACFE "expected store/test,
got call 01de1h" (gotoxy, see above); A9C1 "expected pop
de, got ld bc,00020h"; AF3D "expected string store after
proc_A1F4, got call 0058ch"; B0BD "bad primary push hl";
B59B/B64D "expected ld, got call 0a625h" (0A625h = user
proc; B59B dump shows `call 0a71fh; call 0058ch; nop xN` —
inline literal after a call, literal-resync family). Main
body: "expected call 01756h, got push hl" at 47819
(multi-arg write followed by push — same family as
A71F/A866).

Why the draft cannot be a compile base (root cause, not
per-proc): the decompiler merges records that share a tail
layout into one CASE record (datafile / p_nodrec /
p_nbfrec all collapse into r_603/r_488), so declarations
like `proc_7BCF(v_F179: r_488ptr)` and `proc_8086(VAR
v_F0D3: r_603)` fail PPAS type checking (Error 36) at call
sites that pass the real record type. Un-merging the types
throughout is a rewrite, not a repair — the rename pin
avoids it by keeping DBS's own types.

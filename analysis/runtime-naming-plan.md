# RUNTIME.ASM naming plan — evidence assessment 2026-12-26

Goal: replace neutral `r_XXXX`/`L_XXXX` labels with meaningful
names **only where evidence supports the name**, and name the data
structures of the config header and TPA. Ground truth stays the
byte oracle: every rename batch must re-assemble byte-identically
(7,694 B vs `work/program.com[:0x1E0E]`).

Evidence tiers (CLAUDE.md rule): DOCUMENTED (vendor doc/DR manual),
VERIFIED-BINARY (byte-level check performed), HYPOTHESIS (reasoned
guess — never good enough for a *semantic* name, only for a TODO).
Names must describe **behaviour read from bytes or docs**, not
intended purpose guessed from vibes. Descriptive names of verified
behaviour (e.g. `TRUE_IF_Z` for `ld hl,1/ret nz/dec hl/ret`) are
allowed; functional guesses (`READ_CHAR_helper`) are not.

## Current state

- 126/136 vendor SYM labels applied; 390 named call/jp refs;
  123 neutral `r_XXXX` helper labels; data spans carry string
  comments. (See analysis/runtime-asm.md.)
- Call graph over the prefix extracted from
  `analysis/runtime-disasm.asm` (102 helpers with caller/owner and
  callee sets) — the basis for the clusters below.

## Tier 1 — can name NOW (DOCUMENTED or VERIFIED-BINARY)

EXECUTED 2026-12-26 (batch 1): config field `equ` map emitted after
the config-head span (13 fields; vectors verified 0000h except
PP_ENTRY=01EC/PP_EXIT=020D; grep-verified that NO prefix code
reads these fields — they are inherited from the PPAS.COM image,
which the comments state); `TRUE_IF_Z`/`TRUE_IF_NZ`/`TRUE_IF_NC`
named (NC block at **06E7**, not 06E8 — the `call r_07AE` is
3 bytes); all 123 helper comments now carry the caller set from
the call graph (e.g. `r_0A49: called from 13 site(s): REAL_ARCTAN
x5, REAL_LN x3, REAL_SIN x2, REAL_ADD x1, REAL_SQRT x1,
REAL_ROUND x1`). Byte-identity re-verified.

### 1a. Config header 0103h..026Bh (generated .COM system area)

`analysis/installer-doc.md` (vendor INSTALL.DOC) gives the layout
of this block for PPAS.COM **and installed .COM programs**:

| addr | size | field (INSTALL.DOC) |
|------|------|---------------------|
| 0103 | 2 | `pstwd` magic — must be 9090h |
| 01D6 | 2 | GOTOXY driver address |
| 01D8 | 2 | console status driver |
| 01DA | 2 | console input driver |
| 01DC | 2 | console output driver |
| 01DE | 2 | list output driver |
| 01E0 | 2 | auxiliary output driver |
| 01E2 | 2 | auxiliary input driver |
| 01E4 | 2 | PolyPascal entry routine |
| 01E6 | 2 | PolyPascal exit routine |
| 01E8 | 2 | editor entry routine |
| 01EA | 2 | editor exit routine |
| 01EC | 128 | user patch area (end 026B) |

Before emitting `equ` labels, VERIFIED-BINARY-check each in
`work/program.com`: driver vectors must be referenced as vectors
(`jp (hl)`/`call (hl)` after `ld hl,(XXXXh)`) from the I/O
routines, and the zero-vector ⇒ BIOS fallback must be visible in
the console paths. Editor-table fields (help FCB at edofs+10Bh,
error-file at edofs+117h, workfile at edofs+123h — `edofs` is the
word at 0101) get the same check; runtime-routines.md notes for
010Dh/011Ch/0130h must be re-derived from `edofs`, not trusted.
Names: `CFG_PSTWD`, `VEC_GOTOXY`, `VEC_CONSTAT`, ...,
`CFG_PATCH` (all DOCUMENTED-typed comments).

### 1b. Boolean normaliser tails in LD_REAL (VERIFIED-BINARY today)

`06C1: ld hl,1 / ret z / dec hl / ret`; `06D4:` same with
`ret nz`; `06E8:` same with `ret nc`. Reached only by `jr` after
`call r_0C1B/r_09ED/r_07AE` predicate calls inside the LD_REAL
body (06A4h). Descriptive names now: `TRUE_IF_Z`, `TRUE_IF_NZ`,
`TRUE_IF_NC` + comment `; HL := 1 if <flag>, else 0 (LD_REAL tail)`.

### 1c. Caller-set comments for every remaining r_XXXX

Cheap, zero risk, no invention: replace the generic
`contract not yet characterised` with the actual caller list from
the call graph (e.g. `r_0A49: called x8 from REAL_LN, x2 REAL_SIN,
x1 REAL_ADD`). This is the evidence base for Tier 2 names.

## Tier 2 — nameable after a short decode (VERIFIED-BINARY pending)

Candidates clustered by exclusive caller sets (each: read body at
true byte boundary, check reg contract, then name):

1. **REAL_DIV private block** `0B89,0BAE,BB6,BB7,BC2,BC3,BCE,BE8,C02,C2F`
   — called (almost) exclusively from `REAL_DIV@0A3B` plus
   INT_TO_REAL/INT_TO_REAL-adjacent. Once decoded: `DIV_<step>`
   names describing the verified step (shift, round, denorm...).
2. **INT_TO_REAL private block** `1115,111F,1121,1127,11B9,11BC,
   125A,1272,1275,1281,12F4` + `r_047D` — same treatment.
3. **REAL package shared helpers** `0A49(13), 0ABD(10), 0AD3(11),
   0B31(10), 0C1B(12), 0FC2(7), 0FE8(6)` (+0F6A..0FDE group) —
   shared by REAL_LN/SIN/COS/DIV/ADD; highest value, decode
   first: likely operand unpack/pack/normalise on the 4-byte
   mantissa+exp layout. Name after the decoded invariant.
   PARTLY EXECUTED 2026-12-26 (batch 3): `REAL_CMP_EXP` (0C1B,
   batch 2), `REAL_LOAD_ZERO` (0FC2 — loads mantissa 0 / exponent
   81h; constant slots +8h mantissa 490FDAA2h identity unconfirmed,
   +10h = 1/sqrt(2), +18h = ln2 by exact 32-bit match),
   `REAL_SWAP_SHADOW` (0FE8 — push bc/de/hl / exx / pop). 0A49
   (add/align core via r_0BB6 loop), 0ABD (sign-clear `xor 080h`
   on B'), 0AD3 (8-iter shift/accumulate via r_0B89), 0B31
   (restoring divide via r_0BE8/r_0C02) carry VERIFIED-BINARY
   comments but keep r_ labels until the register contract
   (IX work window, A-count loops) is pinned. REAL layout
   discovered: mantissa B'..E' (+ guard byte H, sign = bit 7 of
   B), exponent byte L, operands via shadow set. Batch 4 (2026-12-26):
   series cluster named — `REAL_FETCH_NEXT` (0FAA: IX window += 6,
   loads 6-byte REAL record (ix+0)=L (ix+1)=H (ix+2)=DE (ix+4)=BC),
   `REAL_SERIES_LOOP` (0F85: A-term fetch/add/mul loop; EXP+ARCTAN),
   `REAL_POLY5_0F46` (0F6A: 5-term evaluation over the 0F46h
   coefficient table; ARCTAN x2; coefficient identities like
   2EBA2EBAh ~ 0.1825 stay HYPOTHESIS). 0FF0 decoded as a RND_STEP +
   32-shift left-justify normalise (fits RANDOM_REAL) but has NO
   call sites in the walk — left unlabelled per Tier 3 rule.
4. **Small verified-idiom helpers** (each a 1-screen decode):
   `079D` (SHL/SHR common step), `07AE` (predicate feeding
   INT_GE/LE/GT + TRUE_IF_NC tail), `081E` (ODD core), `09EC`
   (string-compare core feeding STRING_EQ/NE/GE), `07CE` (RANDOM
   LFSR step — both RANDOM_INT and RANDOM_REAL), `1C46`
   (RENAME/ERASE shared unlink), `1E36/1E38` (runtime-error raise
   tails called by range checks + REAL_ADD).
   EXECUTED 2026-12-26 (batch 2): `SHIFT_CLAMP16` (079D), `INT_CMP`
   (07AE), `DIVMOD_BYTE` (081E), `STR_CMP_ORDER` (09EC, exactly 6
   call sites = the STR relational builtins), `RND_STEP` (07CE),
   `REAL_CMP_EXP` (0C1B), `TRUE_IF_Z_OR_C` (06FA),
   `TRUE_IF_NZ_AND_NC` (070E), `EXEC_ERROR_PC` (1E36), `EXEC_ERROR`
   (1E38); comment-only upgrades for 1C46 (FCB role stays
   HYPOTHESIS) and 0343 (low-memory stub install, VERIFIED-BINARY).
   Error numbers cross-checked against manual App. G "Korselsfejl"
   (`docs/manuals/manual_ocr.txt`, format `EXECUTION ERROR nn AT
   PC=aaaa`): observed nn = 01 streng-overflow, 02 ulovlig
   strengposition, 03 FP overflow, 07 trunc/round, 08 index, 09
   skalar, 0A heap/stak, 0B overlay ikke fundet — all 8 match the
   call-site contexts (DOCUMENTED + VERIFIED-BINARY). CAUTION:
   `09ED` was an earlier misdecode (re-entry into the 3rd byte of
   `ld hl,00004h` at 09EC — bytes `21 04 00`); it is NOT a routine
   and appears nowhere in the disassembly.
5. **Typed-file helpers** `1471/149B` (rewrite prologue), `14C2`
   (close flush), `1939`, `19CA/19DE` (typed int write buffer),
   `1A8A` (typed seek/read/write) — name after decoding against
   the file-descriptor layout (DOCUMENTED: +0 length, +8/9 record
   no, +12..47 FCB, +48..175 buffer — manual-findings.md,
   patterns.md).
6. **Console input core** `159B` (7 callers across
   INPUT_SELECT/READLN_SKIP/READ_CHAR), `1620/1654/1666`.
7. **TPA pointer cells** `1EB2..1EBB`, `1ED1 (pptr)`, `1ED5
   (sysout)` — currently HYPOTHESIS from fixup diffs; promote by
   the two-program experiment: compile two .COMs differing only
   in code size, diff which cells of the TPA area move — cells
   that track code end get `equ` names (`TP_HEAP_BASE`,
   `TP_CODE_END`, ...). DOCUMENTED via DR manual where possible.

### EXECUTED Tier 2.5 batch 7 (2026-12-26, READ numeric parsers)

- **KEY FINDING: cell (00E0h) is the iores class.** 1666 sets it to
  09h = "Fejl i numerisk værdi", matching the manual App. F I/O-fejl
  table (read/readln numeric format errors). Earlier comments that
  called (00E0h) a "mode gate"/"error class" are consistent: one
  cell, iores semantics. VERIFIED-BINARY + DOCUMENTED.
- 1620 -> READ_TOKEN_005D: token reader into the 30-byte work buffer
  at 005Dh (skip chars < 21h and the 1Ah EOF marker via r_159B, NUL
  terminate). 1654 -> TOKEN_CHECK_SIGN: peek 005Dh, Z if empty,
  B=1 + IX past a leading '-' (2Dh).
- 1666 comment-only: post-parse check, iores=09h + scf if the token
  buffer is empty. 1939 / 19CA comment-only (typed-write buffer
  state: (00F7h) mode byte bit0/bit1, descriptor bit 4 = pending
  buffered record). 19DE -> TYPED_WRITE_RECORD: BDOS 1Ah random
  write flush (descriptor bit 5 = dirty gate).
- Metric after batch 7: r_XXXX labels 105.

### FALSIFIED Tier 2.1/2.2 "INT_TO_REAL private block" (2026-12-26)

- The address list (1115, 111F, 1124, 1141, 118D, ..., 12F4) does NOT
  form a call-graph cluster: grepping both the raw walk and the
  generated RUNTIME.ASM shows NO call sites for 14 of the 16 listed
  addresses (only 1115/111F x2 from 10C6..10E8, 125A x1, 12F4 x3).
  The earlier note (from the batch-1 comment) pattern-matched data
  operands or was misremembered -- same failure class as the 09ED
  fake routine. No names assigned; the conversion-cluster question
  stays open and needs a fresh call-graph extraction (if pursued at
  all) starting from the actual `call` targets inside 10FC..127B.
- TPA-cell two-program experiment (§2.7): SKIPPED as low-yield --
  (00E0h)=iores, (00EFh)=breakflag, (00F0h)=file ptr, (00F6h)=mode
  and the descriptor cells are already pinned by VERIFIED-BINARY
  code evidence, and no cpmemu memory-dump hook exists to make the
  experiment cheap.

### EXECUTED batch 8 (2026-12-26, predicate-tail pattern sweep)

- Owner spotted `L_0722` = `ld hl,1 / ret c / dec hl / ret`
  (TRUE_IF_C). Systematic sweep of the whole walk for the
  `ld hl,1 + cond ret` family found exactly 5 members: 06C1
  (ret z), 06D4 (ret nz), 06E7 (ret nc), 06FA (z or c), 0722 (c);
  mirror family `ld hl,0 + cond ret + inc hl` gave 070E (nz and nc)
  + 1A7F (ret nz/inc = HL=1 if Z, no absolute callers). All named
  except 0722 -> **TRUE_IF_C**; callers INT_LT (fall-through),
  REAL_LT, STRING_LT (jr) -- the six relational operator tails are
  now a complete named family.
- Negative results (no absolute call/jp/jr targets; block-internal
  tails or data; Tier 3, left unnamed): 1A7F, 1838 (`ld hl,1/ret`),
  183C and 103B (`ld hl,0/ret`).
- Follow-up (owner reading of INT_DIV confirmed from the body):
  INT_DIV gets a pseudocode comment -- sign XOR saved on stack,
  INT_ABS x2, 17-iteration restoring division (quotient in DE via
  rl), negate tail shared with INT_ABS via r_07BF. INT_MUL got the
  matching shift-and-add pseudocode (owner request). Converter now
  emits a blank line after every unconditional `ret` (block layout).
- Value oracle added (2026-12-26): pip `z80` (Mendetz) runs the real
  prefix bytes; INT_DIV/INT_MUL/INT_MOD confirmed on real machine
  code (trunc-toward-zero div; remainder sign = dividend sign; mul
  wraps: 32767*2=-2, 255*255=-511). Operand order corrected from
  the simulation: INT_DIV takes DE = dividend (left), HL = divisor
  (right) -- first hand-carry model and first operand order were
  both wrong; emulator caught them. Pseudocode rewritten as
  pseudo-C (owner preference). r_07BF -> NEGATE_HL (cpl/cpl/inc hl
  = two's-complement negation, NOT bitwise-not: the `inc hl`
  matters -- owner hypothesis !HL refined from bytes).

- Byte-level follow-up (batch 10, 2026-12-26): pseudo-C rewritten
  as **pseudo-Pascal** headers (owner: "rigtig pascal endnu
  bedre"), and each machine instruction now carries a trailing
  comment with the Pascal statement it realises (new `INLINE_COM`
  map in the converter, keyed by address; applied in both the
  plain-instruction and rel_fixups emission paths). Scrutiny
  during alignment falsified the earlier "remainder discarded"
  claim for INT_DIV: after the loop DE holds the signless
  remainder (that is exactly what INT_MOD's `ex de,hl` picks up
  before sign-adjusting by the dividend). VERIFIED-BINARY.
  Follow-up (owner): trailing comments are tab-padded to a fixed
  column (32) by `align_tabs` in the converter, so the comment
  column is uniform regardless of instruction length.

## Tier 3 — do NOT name yet

- ENTRY_INIT startup cluster (`026C..0509`, ~20 helpers): caller
  sets meaningless (init chain), semantics need control-flow
  reconstruction first.
- BDOS dispatch 0264h..0324h, `0320/0324` (callers outside the
  walk), `0F1C..0F69` random-seed table (HYPOTHESIS),
  1E9B..1EA2 ERROR-string/code undecidable region.
- Anything whose caller set is only `?` (unreached by the walk) —
  e.g. re-check `1E21`, `026C` callers after boundary fixes.

## Execution protocol (per batch)

1. Decode candidate bodies at TRUE byte boundaries (fresh z80dasm
   slice at the exact start; walk-alignment artefacts have already
   bitten once — 06A1 `call 6D4h` was fake).
2. State register contract from callers (what's in A/HL/DE/BC on
   entry, flags/regs on exit) with a worked example per the
   comment style rule.
3. Pick name from verified behaviour; tag the comment with its
   evidence tier. *(Note 2026-12-27: `tools/disasm_to_pasmo.py` was
   retired — naming and comment edits now go directly into
   `samples/source/RUNTIME.ASM`.)*
4. Assemble via `./tools/verify_runtime.sh` (pasmo in Docker + byte
   compare against `work/program.com[:0x1E0E]`), assert byte-identity.
5. Commit 5–10 names per batch (branch → merge --no-ff → push),
   report metric: named refs / remaining r_XXXX.

Suggested order: 1a+1b+1c (documentation-only, one batch) →
Tier 2.4 quick wins → 2.3 REAL shared → 2.1/2.2 private blocks →
2.5–2.7 → Tier 3 only with owner go.

## Batch 13 (2026-12-26): RNG LCG + fill/hex/uppercase family

- RND_STEP plate REWRITTEN from the value oracle (work/rnd_probe.py,
  patched py3.9 z80 emulator): seed(4 B @00D8h) := seed*129 +
  361962E9h mod 2^32 (LCG; rr-chain = *128, fold-in +seed => *129);
  BC = HiWord(new seed). Old "rotates, adds 62E9h" text was wrong.
  Per-instruction pseudo-Pascal INLINE_COM 07CEh..0801h.
- RANDOM_INT (vendor 0775h) + RANDOM_REAL (vendor 0FF0h) plates via
  new DESCRIPTIVE support in the syms-only emit branch; interval
  claims kept as HYPOTHESIS.
- Owner-identified, byte-verified: FILL_QUEST (044Eh, '?'=3Fh),
  FILL_SPACE (0452h), FILL (0454h FillChar-style djnz), UPPERCASE
  (047Dh 61h..7Ah -> -20h), WRITE_HEX_DIGIT (0494h DAA nibble->hex +
  tail CONOUT).
- WRITE_STRINGZ plate: owner's inline-literal-after-call ex (sp),hl
  trick documented (code = data; return lands past the NUL).
- CALL_CONOUT_SAVED renamed CONOUT (owner); unique — no vendor CONOUT
  exists (the earlier "vendor CONOUT@1C34" note was wrong, PPAS.SYM
  has no 1C34 entry).
- Gate: pasmo --alocal rc=0, cmp IDENTICAL.

## Batch 14 (2026-12-26): EXECUTION ERROR map (appendix G) + helpers

- Owner hint confirmed: A value loaded before every `jp EXEC_ERROR` /
  `EXEC_ERROR_PC` = manual appendix G "Kørselsfejl" number (hex);
  report format "EXECUTION ERROR nn AT PC=aaaa" (manual_ocr.txt
  ~11381). Generator post-pass now annotates all 12 `ld a,NNh` sites
  (13 jp sites; REAL_LN shares one load between two jumps).
  01 string overflow, 02 string position, 03 FP overflow, 04 div by
  zero, 05 sqrt arg, 06 ln arg, 07 trunc/round arg, 08 index range,
  09 scalar/subrange range, 0A heap/stack collision ({$K+}), 0B
  overlay not found. Call-site contexts corroborate every mapping
  (e.g. 04 follows a zero-divisor test, 08 follows the
  sbc/add range-check idiom, 0B sits in the overlay region).
  Ground truth: manual (independent of the runtime) -- oracle OK.
- r_04FE -> WRITE_STRING_LEN (Pascal length+bytes to CONOUT; owner).
- r_0509 -> CLAMP_BYTE (A := 0 / L / FFh clamp of HL; owner model
  byte-verified incl. carry set on the negative path).
- REAL_LOAD (vendor 056Bh): DESCRIPTIVE corrects the catalogue "alt
  bank" note -- loads 6-byte real from (HL) into (HL,DE,BC) as three
  LE words (owner-confirmed).
- Gate: pasmo --alocal rc=0, cmp IDENTICAL.

## Batch 15 (2026-12-26): OUT_CHAR + text flush + CLEAR_REAL

- r_16F6 -> OUT_CHAR: char output core (iores test, text-record
  append at desc+2Eh/+2, else device dispatch via 00B0h jp
  trampolines by desc type; WRITE_CHAR is `ld a,l; jp OUT_CHAR`).
- r_173C -> FLUSH_TEXT_BUF (HYPOTHESIS name): pending-count check,
  r_19EA C=15h, failure => (00E0h) := 08h.
- r_0BAE -> CLEAR_REAL: six xor-a stores zero the real bytes
  (L,B,C,D,E,H).
- Gate: pasmo --alocal rc=0, cmp IDENTICAL.

## Batch 16/17 (2026-12-26): real-shift helpers, helper survey, LISTOUT fix

- Named (gate green before survey): POP_REAL_SHADOW (0AB7h),
  SHR_REAL_0/SHR_REAL (0BB6/0BB7 rr-chain, carry-in used by
  REAL_DIV for quotient bits), SHL_REAL_0/SHL_REAL (0BC2/0BC3).
- analysis/runtime-helpers.md: role analysis of ALL 82 remaining
  r_ helpers (owner request), grouped console/set/int/real/text/
  file/trivial, confidence-tagged. Highlights: BDOS_ENTRY 0320h
  (jp table at BDOS+DE), EMIT_CHAR 1121h string builder, decimal
  chain 0802h (10000/1000/100/10), set-bitmap addressing 05F9h,
  descriptor/mode-cell (00F0h/00E0h/00F7h) file cluster.
- Real constants value-decoded (VERIFIED-VALUE): 0FDEh mantissa
  0B17217F7h/2^32 = ln 2 to 2^-32; 0FCAh = pi/4 (scale HYPOTHESIS);
  0FD4h = sqrt(2)/2 -- confirms (B|80h)CDE/2^32 mantissa format.
- 02EAh plate was WRONG ("FCB copy + OPEN"): real bytes are the
  LIST device (VEC_LISTOUT 01DEh / BDOS DE=0Ch). Now
  DRIVER_LISTOUT; 02FA plate cleaned (aux out, printer=02EA).
- Gate: pasmo --alocal rc=0, cmp IDENTICAL.

## Batch 18 (2026-12-26): helper-name promotion (VERIFIED-BINARY tier)
Promoted 26 names from analysis/runtime-helpers.md into DESCRIPTIVE:
BDOS_ENTRY, JP_HL, SET_BYTE_ADDR, RET_IF_NEG, RLA_RET, INT_TO_DECIMALS,
TEST_POS_ZERO, RAISE_STR_OVERFLOW, RAISE_HEAP_STACK,
REAL_SET_SIGN_IF_EXP0, REAL_ADJ_EXP, REAL_ADD/SUB_SHADOW, REAL_CMP_MANT,
LOAD_REAL_IX, REAL_CONST_PI/SQRT2/LN2, FETCH_WORK_CHAR, EMIT_ZERO,
EMIT_CHAR, FORMAT_END, EMIT_ONE_E, IORES_SET_0F/0E, UNPACK_DESC,
WRITE_STRING_LEN (dedup: existing 1A8A plate renamed). HYPOTHESIS-tier
roles stay in comment text only. Labels 233 -> 255.

## Batch 19 (2026-12-26): pseudo-code comment blocks (owner request)
Owner: "det du forstår nu må du gerne tilføje pseudo-kodekommentarer til".
Added INLINE_COM Pascal-style blocks over the verified helper bodies:
CONOUT (saved-reg b6 call), WRITE_HEX_DIGIT (DAA nibble), UPPERCASE,
CLAMP_BYTE, REAL_LOAD (6-byte unpack incl. pop-hl trick), SET_BYTE_ADDR,
POP_REAL_SHADOW, SHR/SHL_REAL (rr/rl mantissa chains), REAL_ADD/
SUB_SHADOW (exx adc/sbc chains), REAL_CMP_MANT, LOAD_REAL_IX,
BDOS_ENTRY, FETCH_WORK_CHAR/EMIT_ZERO/EMIT_CHAR (STR_REAL builder).
Bodies read from analysis/runtime-disasm.asm this session.
Gate: pasmo rc=0, byte-identical.

## Batch 20 (2026-12-27): pseudo-code, file/typed-IO cluster
Owner "fortsæt". INLINE_COM blocks over the descriptor-cell cluster:
INPUT_REFILL (159B), NEXT_RECORD (15C7), RESET_OPEN prelude (1471,
CP/M SELECT/DELETE/MAKE fn mapping), IORES_SET_0F/0E arms (18E0/1A56),
SEEK_ZERO_INIT (1A5C), SET_DESC_MODE (1939), TYPED_WRITE_PRE (193D),
TYPED_WRITE_EOF (1973), LDI record-copy (198C), RECORD_COUNT_BUMP
(1996 incl. flush fn 22h note), PAD_IF_MODE (19CA), BDOS_REC_IO
(19EA), UNPACK_DESC (1A8A), SET_DESC_GATE (1C46), BANNER_PRINT (1EBA).
All bodies re-read from disasm; HYPOTHESIS parts labelled. Gate green.

## Batch 21 (2026-12-27): pseudo-code, real-arithmetic cluster
INLINE_COM blocks: shadow sign/exponent tests (0A49/0A50/0ABD),
normalise+compare (0AC4), zero-exponent sign mark (0ACB), series
alignment (0AD3), exponent difference (0B31), bias adjust (0B89),
series frame (0F70), scale-down shr2 (12F4), WRITE_HEX_HL/BYTE
(0486/048B). Bodies re-read from disasm; gate green.

## Batch 22 (2026-12-27): pseudo-code, integer/text cluster
INLINE_COM: INT_TO_DECIMALS (10000/1000/100/10 chain), READ_INT radix
'$' dispatch, numeric-read EOF gate (iores 09h), EXP_DIGIT_CAP,
DIGIT_LOOP/'.' emit, EXP_SIGN_EMIT, FORMAT_SETUP zero-fill,
DIGIT_BUMP rounding carry, REAL_ZERO_INIT, EXP_RANGE_CHECK window,
FETCH_DIGIT validate, DEC_EXPAND (PWRTEN). Gate green.

## Batch 23 (2026-12-27): shift-count validator + signed compare
Owner readings confirmed against bytes: _skip @07AA = "0 with Z set,
value not 0..15" (r_079D = vendor SHIFT_CLAMP16 -- validated shift
count, B = loop counter); rla/ret @07BA renamed RLA_RET ->
RETURN_C_IS_BIT7 (owner name; sole entry is the jp-m opposite-signs
branch of INT_CMP @07AE -- verified: no other refs in the prefix).
INLINE_COM added for 0792 shr-loop, SHIFT_CLAMP16, _skip, INT_CMP.
Gate green.

## Batch 24 (2026-12-27): pseudo-code, console/INSTALL misc
INLINE_COM: ODD (owner: HL := HL and 1), CONSTAT_SAVED (00B3h
trampoline + shared epilogue), WRITESTRZ_WRAPPER, FCB_DEFAULT_SETUP
(INSTALL answer scan + 0065h fill), wildcard gate, MATCH_KEYWORD
(cpir 14-byte table @046Fh), CONFIG_TABLE_OUT menu print, KEYPRESS_IX
(IX := (00F2h)), REINIT_PROGRAM (SP := 0100h relaunch),
FRAME_TRAMPOLINE (stack rebase tail), RETRY_MSG. Gate green.

## Batch 25 (2026-12-27): owner cosmetic rewrites (bytes unchanged)
- rnd_seed_lo/rnd_seed_hi equates (00D8h/00DAh comm-area LCG seed
  words; owner naming); seed operands rewritten via post-pass.
- INT_TO_DECIMALS divisor chain as decimal constants 10000/1000/100/10.
- IX buffer note in INT_TO_DECIMALS comment (digits stored as chars
  +'0'; owner observation).
- Owner confirmed READ_INT (r_0833) radix dispatch: '$' -> hex else
  decimal; existing comment already matched.
Gate green: rc=0, byte-identical.

## Batch 26 (2026-12-27): READ_INT promotion (owner reading)
r_0833 -> READ_INT: text->integer parser at (IX); '$' prefix -> C=0
hex mode (A-F via sub 7), else decimal digits only (owner: "C holder
radix, max '9' eller 'A'..'F'"); byte-verified at 0833..085A. Inline
comment corrected ('$' skip, not sign). Gate green.

## Batch 27 (2026-12-27): STR_CONCAT pseudo-code (owner reading)
Owner frame model byte-verified over 0879h..08A0h: pop ix takes the
return address (returned via jp (ix)); two strings sit on the stack
addressed SP-relative; total length guard via 8-bit add -> error 01
(>255 impossible); SP lowered to allocate the result right after the
strings; ldir/lddr copy length byte + bodies back-to-back.
Gate green.

## Batch 28 (2026-12-27): STR_LEN pseudo-code (owner reading)
08DFh..08ECh byte-verified: IX := ret addr (jp (ix) return); string
body popped via SP := SP + len + 1; len comes from the arg word low
byte (passed by value, length byte itself never read); result in
A := HL := len. Gate green.

## Batch 29 (2026-12-28): HL_TO_A rename + STR_POS deep comment + POSN value oracle

- CLAMP_BYTE -> **HL_TO_A** (owner: "CLAMP_BYTE er HL_TO_A"). Body
  0509h verified: saturating clamp HL->A (HL<0 -> A=0 CF set; H=0 ->
  A=L; else A=FFh). No PPAS.SYM entry; owner-chosen name.
- STR_POS got the requested thorough comment (08EEh..092Dh). Key
  insight from re-trace: the PUSH BC/DE/HL at 090Ah is a REGISTER
  BANK - the mismatch path's POPs restore B (len sub) per window, so
  there is NO cumulative-budget bug (an earlier hand-trace model
  claimed one; falsified by the oracle below).
- **POSN.PAS value oracle** (10 pos() cases, run on cpmemu):
  pos('BC','ABCD')=2, pos('BD','ABCD')=0, pos('AB','AA')=0,
  pos('AB','AAB')=2, pos('BC','AAB')=0, pos('AB','XABY')=2,
  pos('A','A')=1, pos('AB','ABC')=1, pos('ABC','ABCABC')=1,
  pos('WORLD','HELLO WORLD')=7 - pos() is CORRECT (1-based, 0 = not
  found). PolyPascal-80 string type syntax learned: string[20]
  fixed-capacity; string NOT allowed as value-parameter type
  (Error 6); literals allowed directly in pos().

## Batch 30 (2026-12-28): blank line after `jp (ix)`

Owner: `jp (ix)` ends a block like RET -> blank line after it too
(only when bare at line end, same "clean block end" rule as `ret`).
Gate IDENTICAL.

## Batch 31 (2026-12-28): STR_INSERT documentation + STRPOS_HL_TO_A rename

- TEST_POS_ZERO -> **STRPOS_HL_TO_A** (owner name, 0A19h). Raw-byte
  check corrected my first reading: jr disp is +3 (dasm `$+5` display
  misled) so BOTH HL==0 and H!=0 (pos>255) raise error 02; A := L.
- STR_INSERT (095C, vendor name from PPAS.SYM) documented per owner:
  INSERT(src,dest,pos) (STRBUILT: insert('X', s, 1)); dest passed BY
  REFERENCE, its frame pointer popped and stashed in scratch cell
  **$F6h** (re-read at 0992h/09B9h by the two block movers); src is
  the inline [len][body] frame at (SP); B = capacity (caller-set,
  HYPOTHESIS); new len = min(src+dest, B); lddr opens room, ldir
  copies src in; exit pops both args via the src len byte.
- $F6h is a general scratch cell (also byte-stored at ~1674h region).

## Batch 32 (2026-12-28): blank line after unconditional jr/jp block ends

Owner: an unconditional `jr`/`jp` can also end a block. Spacing pass:
`ret` and `jp (ix)` always get a blank after; unconditional `jr`/`jp`
(no comma before any `;`) get one only when the next line is a label
(clean block end). 51 blanks added; gate IDENTICAL.

## Batch 33 (2026-12-28): L_0A28 -> RETURN_OR_OVERFLOW_ERR

Owner name. Shared REAL epilogue: REAL_ADD falls through after
call r_0A49; REAL_ABS/MUL/DIV tail-jr to it. `ret nc` returns to the
ORIGINAL caller (tail-jr semantics); CF -> error 03 (FP overflow,
appendix G) via EXEC_ERROR_PC. Label + 3 jr refs renamed; gate
IDENTICAL.

## Batch 34 (2026-12-28): REAL_DIV div-by-zero prologue annotated

Owner reading: exx/ld a,l/or a/exx tests the SHADOW bank's exponent
byte (divisor lives in the shadow real); exponent 0 -> divisor 0.0
-> jp z raises error 04 (A preloaded, Z survives exx). Same
zero-exponent idiom as r_0A50 / r_0A49. Gate IDENTICAL.

## Batch 35 (2026-12-28): REAL *_WORK names + real-format cross-check

- Owner names: r_0ABD -> REAL_ABS_WORK, r_0AD3 -> REAL_MUL_WORK,
  r_0B31 -> REAL_DIV_WORK; matching pattern (entry -> call WORK ->
  shared epilogue): r_0A49 -> REAL_ADD_WORK. (REAL_SQR reuses MUL
  core via REAL_SWAP_SHADOW 0FE8h; SIN/COS/LN use r_0FCA argument
  handling -- no single WORK core, left unnamed.)
- REAL format question answered from manual ch. 23.1.2 (DOCUMENTED,
  docs/manuals/manual_ocr.txt ~8696): 6 bytes, @+0 exponent bias
  $80 ($00 => value 0), @+1..@+5 = 40-bit unsigned mantissa
  LSB-first, value = mantissa/2^40 * 2^(E-$80), normalised with
  hidden MSB, sign = bit 7 of @+5. NOT the ZX Spectrum 5-byte
  format. Runtime corroboration (VERIFIED-BINARY) added to
  patterns.md P4; REAL_LOAD plate cites it. z88dk math48 comparison
  dropped by owner.

## Batch 36 (2026-12-28): Math48 lineage + routine renames (owner-sourced)

- Owner supplied pasta80 rtl/math48 listing (Anders Hejlsberg /
  Blue Label Software 1980) -> PolyPascal-80 FP core seq-matches
  Math48 instruction-for-instruction. Directive: use Math48 names.
- Full map in analysis/math48-mapping.md; cache + sha256 in
  archive_cache/pasta80/ (PROVENANCE.md). patterns.md P4 extended.
- Renames (earlier names kept in plates): r_0A49/REAL_ADD_WORK ->
  FPSUB, r_0A50 -> ADD1, REAL_ABS_WORK -> FPADD, r_0AC4 -> SUB1,
  REAL_SET_SIGN_IF_EXP0 -> FPNEG, REAL_MUL_WORK -> FPMUL,
  REAL_DIV_WORK -> FPDIV, REAL_ADJ_EXP -> EXPSGN, CLEAR_REAL ->
  ZERO, SHR_REAL_0/SHR_REAL -> SRIGHT/RIGHT, SHL_REAL_0/SHL_REAL ->
  SLEFT/LEFT, REAL_ADD_SHADOW -> ADDAC, REAL_SUB_SHADOW -> SUBAC,
  REAL_CMP_MANT -> CMPAC, REAL_CMP_EXP -> CMP, r_0C25/r_0C2F ->
  CMP1/CMP2, r_0F70 -> COMSER, REAL_SERIES_LOOP -> CALCS,
  REAL_FETCH_NEXT -> GTNCIX, LOAD_REAL_IX -> GETCIX.
  Kept vendor-descriptive: POP_REAL_SHADOW (=ADD10), REAL_SWAP_SHADOW
  (replaces EQUAL), REAL_LOAD_ZERO. All REAL-region r_ labels now
  named; comment cross-refs updated. Gate: IDENTICAL 7694 B.

## Batch 37 (2026-12-28): Math48 FP core as include file (owner task)

SUPERSEDED by batch 38: owner rejected the body (generated vendor
text, not diffable vs math48.asm). The include directive/FP_SPAN
mechanics below remain valid.

- Owner: pull pasta80 math48 files into the project; a copy
  `samples/source/ppmath48.asm` must compile as an INCLUDE from
  RUNTIME.ASM yielding byte-1-1; adaptation minimal; separate
  linker modules? NO -- pasmo is absolute single-target (no
  relocatable objects), CP/M .COM has nothing to relocate; ORG +
  INCLUDE is the module mechanism.
- pasta80 sources already in-project: archive_cache/pasta80/
  (git-tracked since batch 36, sha256 in PROVENANCE.md).
- ppmath48.asm = vendor memory span [0A49h,0C39h) (496 B) as
  canonical source: instruction lines VERBATIM from the gate-verified
  RUNTIME.ASM (pasta80 text cannot be literal body -- vendor glue
  differs, would break 1-1); header = provenance + Math48 lineage +
  register model; plates/comments already carried the Math48 names.
  Routine order = vendor memory order (listing order differs).
- Generator: FP_SPAN=(0x0A49,0x0C39); emits banner + `INCLUDE
  "ppmath48.asm"` at 0A49h and NOTHING else in the span. DESCRIPTIVE
  entries stay (sole purpose: target_label() naming of cross-boundary
  jumps); span plate/INLINE_COM now only documentation of no effect.
- TRAP: pasmo 0.6 resolves INCLUDE relative to CWD (not the
  including file). Gate command must add `-w /work/samples/source`:
  `docker run --rm -w /work/samples/source -v "$PWD":/work pasmo
  pasmo --alocal /work/samples/source/RUNTIME.ASM work/runtime.bin`.
  Without -w the build fails "File 'ppmath48.asm' not found".
- Gate: IDENTICAL 7694 B (first try). Fixtures OK.

## Batch 38 (2026-12-28): ppmath48.asm rebuilt as literal math48 copy

- Owner: ppmath48.asm must be a DIRECT copy of pasta80 math48.asm
  with only the absolute minimal edits, so `diff math48.asm
  ppmath48.asm` shows every adaptation. (Batch-37 body was generated
  vendor text -> not diffable; replaced.)
- Now: original header/EQU/routine text verbatim (lines 1..494 of
  math48.asm), routines reordered to vendor memory layout, everything
  from INT onwards cut (outside vendor span). All deliberate
  instruction changes carry `;VENDOR:` markers:
  ADD1 loop (INC L / JR Z,ADDZ / second DEC L dropped; JR NZ,ADD7),
  SUB1 + RET C, FPNEG drops 2x EX AF,AF', FPDIV prologue (shadow-zero
  test) dropped (label onto LD A,L), DIVI6 DEC L dropped, MUL11
  EX AF,AF' moved after CALL Z,ZERO; FPADD/FPSUB header labels swap
  (vendor sign-entry = FPSUB).
- Generator: DESCRIPTIVE[0AB7] POP_REAL_SHADOW -> ADD10 (owner: use
  math48 labels in RUNTIME.ASM; include defines them).
- TRAPS learned: (a) a raw xxd slice starting mid-instruction can
  show a jr DISPLACEMENT (E1) as POP HL -- I added a phantom POP HL,
  caught by per-block instruction counts vs disasm (vendor block
  counts: A4 B73 C4 D3 E7 F63 G53 H23 I8 J7 K7 L26 M26 N25 O8 P6 Q8);
  (b) z80dasm `$+NN`/`$-NN` is DECIMAL from the JR instruction's own
  address (corrected in b40; "HEX" here was wrong): JR Z,$+18 at 0A9C
  -> 0A9C+18 = 0AAE = CALL ZERO = ADDZ, so the listing's JR Z,ADDZ
  stands. Verified at 3 sites: 0F8A $+18 -> 0F9C (call FPMUL),
  0FA1 $-21 -> 0F8C (loop head), 0A9C $+18 -> 0AAE.
- Gate: IDENTICAL 7694 B; diff vs math48.asm = 95+/1516- (mostly the
  INT-onwards cut + block reorder). Fixtures OK.

## Batch 39 (2026-12-28): FPADD/FPSUB swap REVERSED (owner question)

- Owner asked whether the batch-38 header swap was certain. Re-check
  of branch targets: 0A49 `jp nz,0AC4` (SUB1 negate path) else fall
  through to ADD1@0A50 => computes AC+AC' on both paths = FPADD;
  0ABD `jp nz,0A50`(ADD1) else SUB1 => AC-AC' on both paths = FPSUB.
  Batch-36 mapping tag was wrong (its own quoted disasm contradicted
  it); batch 38 followed the doc without checking targets. Lesson:
  verify names against branch structure, not the mapping doc.
- CONFIRMED-DOCUMENTED: official Danish manual cached
  archive_cache/jbox/MATH48DK.TXT (sha256 8bdeb5..., ISO-8859-1,
  curl -k due to expired cert) states FPADD: AC=AC+AC' (entry +00),
  FPSUB: AC=AC-AC' (entry +03). pasta80 math48.txt = Bundgaard
  English translation of the same manual.
- Fixed: ppmath48.asm labels back to FPADD@0A49/FPSUB@0ABD (+ header
  note), generator DESCRIPTIVE names + plate texts (0A28 "after
  FPADD", CALCS "add via FPADD/ADD1" -- CALCS calls 0A49 at 0F94/
  0FA7 VERIFIED-BINARY), mapping doc table rows.

## Batch 40 (2026-12-28): second Math48 include -- ppmath48b.asm

- Owner asked whether the "in prefix but elsewhere" Math48 routines
  (COMSER/CALCS/GTNCIX/GETCIX) could become an include too. Verdict
  YES: span2 = [0F70h,0FC2h) (82 B) emitted as INCLUDE
  "ppmath48b.asm"; generator FP_SPAN -> FP_SPANS list. Gate IDENTICAL
  7694 B.
- Source = math48.asm lines 1140..1199 verbatim + minimal
  ;VENDOR:-marked edits (multiset diff 12 changed/removed, 11 added,
  all marked or explained in the file header):
  COMSER verbatim; GTNCIX verbatim; GETCIX load order L,H,E,D,C,B
  (listing C,B,E,D,L,H -- VERIFIED-BINARY dd6e00/dd66 01...);
  CALCS loop rotated: prologue PUSH AF/EXX/CALL GTNCIX/JR CALC2,
  loop-start CALL FPMUL+POP AF+PUSH AF deleted, CALC2: CALL FPMUL at
  loop bottom, exit CALL AC1 + JP FPADD (listing: CALL GETCIX, EXX,
  JP FPDIV). CALC2 is a new label (name invented here).
- Key discoveries (all VERIFIED-BINARY): 0FE8 "REAL_SWAP_SHADOW" IS
  the listing EQUAL instruction-for-instruction (COMSER's CALL EQUAL
  needs NO edit; earlier mapping row "EQUAL replaced by" was wrong);
  0FC2 "REAL_LOAD_ZERO" is the listing AC1 value in compressed
  encoding (ld hl,0081h + ld b/c/d/e,h -- identical register bytes);
  0FCA = ACPI and 0FDE = ACLN2 constant loaders (values == listing
  0490F/DAA2/2182 and 03172/017F7/D280); 0FD4 constant
  03504/F333/FA81 is NOT in the listing (PolyPascal-own). DESCRIPTIVE
  renamed REAL_LOAD_ZERO->AC1, REAL_SWAP_SHADOW->EQUAL (earlier names
  kept in plates); plate texts updated.
- Constant loaders stay generated (not in span2): they sit between
  routines (0FD4 breaks ACPI/ACLN2 adjacency) and are 4-line
  `ld xx,K` blocks -- minimal include value.
- Corrected batch-38 lesson (b): z80dasm $+NN is DECIMAL from the
  JR's own address, not HEX (proved vs raw displacements at 0F8A,
  0FA1, 0A9C).

## Batch 41 (2026-12-28): AC1 = 1.0 not 0.0; pasmo expression limits

- Owner challenged "real format differs between Math48 and
  PolyPascal". It does NOT at register level: both use the Math48
  accumulator (L=exponent, mantissa (B|80h).CDE.H hidden-bit, B.7
  sign, H guard -- patterns.md P4, VERIFIED-BINARY + manual
  23.1.2). Only the 6-byte MEMORY serialisation differs (GETCIX
  vendor L,H,E,D,C,B <- IX+0..5 = exp-first/LSB-first per the
  manual, vs listing C,B,E,D,L,H). My earlier chat wording
  "exponent in B" was wrong and is retracted; the generator AC1
  plate (b40) inherited it: "= 0.0 in PP format" -> wrong: mantissa
  0 with hidden bit + L=81h = 1.0; zero is exponent 00h (P4
  corollary). REAL_LOAD_ZERO was therefore a doubly wrong name.
- pasmo 0.6.0 expression engine (VERIFIED by probe, pasmo docker):
  integer-only, values held 16-bit -> `EQU 12345678h` then `X>>8`
  yields 0x0056 (truncates BEFORE shifting); 40/48-bit literals
  silently give garbage; floats rejected (`1.5` parse error); no
  `>`/`<` byte operators, no `&`/`AND`. => Constant loaders'
  16-bit halves cannot be computed in pasmo source; they stay as
  literal bytes emitted by the generator (derivation documented in
  plate comments: mantissa/2^32 values).
- Gate: IDENTICAL 7694 B.

## Batch 42 (2026-12-28): AI handoff documentation (owner request)

- Owner asked for all session knowledge stored in-project for the
  next agent, esp. the workflow discussion (converter vs direct
  source editing; is byte-identity a sufficient oracle?). Written
  as "Workflow handoff (batches 13-41)" in analysis/runtime-asm.md
  + pointer section in CLAUDE.md. Docs-only; gate unchanged
  (IDENTICAL at b41).

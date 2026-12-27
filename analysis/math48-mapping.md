# Math48 lineage of the PolyPascal-80 REAL runtime

**DOCUMENTED (2026-12-28, owner-sourced):** the PolyPascal-80
floating-point core derives from **Math48**, "48 bit floating point
mathematics package for Z-80", Anders Hejlsberg / Blue Label
Software (later Borland), 1980, v1.1. Reference listing (Thorleif
Bundgaard translation) fetched by owner from
<https://github.com/pleumann/pasta80/blob/master/rtl/math48.asm>
(and `math48.txt`); cached with provenance in
`archive_cache/pasta80/` (sha256 there). The original Danish manual
(MATH48DK.TXT, pasta80's math48.txt is Bundgaard's English
translation of it) fetched by owner from
<https://www.jbox.dk/rc702/manuals/MATH48DK.TXT>; cached in
`archive_cache/jbox/` (sha256 + curl -k note in PROVENANCE.md there).

Method: instruction-sequence comparison (mnemonics+operands,
comments/labels stripped) of each Math48 routine against the
runtime disasm (`analysis/runtime-disasm.asm`, addresses are
program.com offsets). "seq-match" below = the routine's body
matches our bytes instruction-for-instruction (VERIFIED-BINARY);
vendor glue (error epilogue, branch reorganisation, missing
`EX AF,AF'` pairs) is called out per entry.

## Routine map (ours -> Math48)

| Address | Old name (this repo) | Math48 | Notes |
|---|---|---|---|
| 0A49 | REAL_ADD_WORK (owner b35) | FPADD head | `exx/bit 7,b/exx/jp nz,SUB1`; manual: AC=AC+AC' (label fixed b39, was mis-tagged FPSUB) |
| 0A50 | r_0A50 | ADD1 core, ADD1..ADD10 | full add/align/sub core incl. ADD2-ADD9A branches |
| 0AB7 | POP_REAL_SHADOW | ADD10 | shared pop tail |
| 0ABD | REAL_ABS_WORK (owner b35) | FPSUB head | `jp nz,ADD1`, positive via SUB1; manual: AC=AC-AC' (fixed b39) |
| 0AC4 | r_0AC4 | SUB1 | + `ret c` borrow; only caller FPDIV |
| 0ACB | REAL_SET_SIGN_IF_EXP0 | FPNEG | vendor omits EX AF,AF' pairs |
| 0AD3 | REAL_MUL_WORK (owner b35) | FPMUL | MUL1..MUL5 |
| 0B31 | REAL_DIV_WORK (owner b35) | FPDIV | DIVI1..DIVI6 |
| 0B89 | REAL_ADJ_EXP | EXPSGN (+EXPS1-3) | bias adjust + AC' frame push |
| 0BAE | CLEAR_REAL | ZERO | |
| 0BB6/0BB7 | SHR_REAL_0/SHR_REAL | SRIGHT/RIGHT | |
| 0BC2/0BC3 | SHL_REAL_0/SHL_REAL | SLEFT/LEFT | |
| 0BCE | REAL_ADD_SHADOW | ADDAC | |
| 0BE8 | REAL_SUB_SHADOW | SUBAC | |
| 0C02 | REAL_CMP_MANT | CMPAC | |
| 0C1B | REAL_CMP_EXP | CMP | sign-xor tail of CMPAC |
| 0C25 | r_0C25 | CMP1 | |
| 0C2F | r_0C2F | CMP2 | |
| 0F70 | r_0F70 | COMSER | verbatim (b40; "REAL_SWAP_SHADOW" IS EQUAL) |
| 0F85 | REAL_SERIES_LOOP | CALCS/CALC1 | loop rotated; AC1+JP FPADD at exit |
| 0FAA | REAL_FETCH_NEXT | GTNCIX | |
| 0FAF | LOAD_REAL_IX | GETCIX | byte order ADAPTED, see below |
| 0FC2 | REAL_LOAD_ZERO | AC1 | compressed encoding, identical register bytes |
| 0FE8 | REAL_SWAP_SHADOW | EQUAL | = listing EQUAL verbatim (b40) |

Since batch 40 rows 0F70..0FAF live in the second include
`samples/source/ppmath48b.asm` (span [0F70h,0FC2h), listing lines
1140..1199): COMSER and GTNCIX verbatim; CALCS rotated-loop edits and
GETCIX load-order swap, all `;VENDOR:`-marked. The constant loaders
stay generated: 0FC2h AC1 (compressed; value == listing AC1), 0FCAh
ACPI and 0FDEh ACLN2 (values == listing ACPI 0490F/DAA2/2182 and
ACLN2 03172/017F7/D280, VERIFIED-BINARY), 0FD4h a PolyPascal-own
constant (03504/F333/FA81, not in the listing).

Not Math48 (vendor/PolyPascal layer): the `REAL_*` builtin entries
(REAL_ADD/ABS/SQR/MUL/DIV/...), RETURN_OR_OVERFLOW_ERR (App.G
error glue), REAL_LOAD (056Bh), and the I/O + string builtins.

## ABI / format notes

* Math48 accumulator model AC = (L=exponent, B..H=sign+mantissa),
  AC' = shadow via EXX — identical to our register model
  (patterns.md P4).
* **Memory byte order differs:** the Math48 listing's GETCIX loads
  `C,(IX+0) ... H,(IX+5)` (mantissa byte first), while the vendor
  GETCIX loads `L,(IX+0) ... B,(IX+5)` — exponent first, matching
  the PolyPascal-80 `real` layout of manual ch. 23.1.2 (patterns.md
  P4). So the *arithmetic package* is Math48 but the serialisation
  was adapted to PolyPascal's 6-byte real.
* Math48 bias `EXPN EQU 80H` == the manual's $80 exponent bias.
* z88dk `math48` was NOT compared — owner declined (2026-12-28);
  treat any external "math48" as unverified until checked.

# Real arithmetic and I/O (VERIFIED-BINARY)

Specimen: `samples/source/REAL.PAS` — `x := 2.5`,
`y := 4.0`, `z := x * y`, `writeln` of `z`, `x + y`,
`x / y`. Runtime-verified output: `1.0000000000E+01`,
`6.5000000000E+00`, `6.2500000000E-01`.

A `real` is 6 bytes (DOCUMENTED): byte 0 is the
exponent offset by `$80`, bytes 1–5 the mantissa. The
compiler carries reals in the **alternate register
bank** (EXX) as HL = exponent, DE:BC = 32-bit mantissa.
Three variables occupy 18 of the 26 Data bytes.

## Real literal triples (VERIFIED-BINARY, scaling NOT decoded)

A real constant is loaded as a triple `LD HL,<w1>; LD DE,<w2>;
LD BC,<w3>` (words are little-endian byte pairs of the 6-byte
value) followed by EXX in store context, or pushed as the left
operand of a binary op. Verified triples:

| Literal | HL | DE | BC | Bytes |
|---|---|---|---|---|
| `pi` (CALC) | `02182h` | `0DAA2h` | `0490Fh` | `82 21 A2 0D 0F 04` |
| `100.0` (CROSSREF) | `0087h` | `0000h` | `4800h` | `87 00 00 00 00 48` |
| `65536.0` (CROSSREF) | `0091h` | `0000h` | `0000h` | `91 00 00 00 00 00` |

Byte 0 (low byte of HL) is the `$80`-biased exponent. The
exact exponent/mantissa scaling is **not yet decoded**:
65536.0 has an all-zero mantissa, so a plain mantissa
interpretation cannot reproduce it (an implicit leading bit
convention is suspected but unconfirmed), and permutation/
bias brute force over the three triples above found no
single formula. The decompiler therefore recognises literals
by exact triple lookup (`REAL_LITERALS` in
`tools/ppas_decompile.py`) and fails loudly on unknown
triples rather than guessing. Manual (ch. 3.2): range
1E-38..1E+38, 11 significant digits, 6 bytes.

## Load and store

```asm
; load variable into alternate bank
LD HL,<addr> ; CALL 0056Bh
; store alternate bank into variable
LD HL,<addr> ; CALL 00610h
```

## Literal assignment (`x := 2.5`)

```asm
LD HL,00082h            ; exponent (value + $80)
LD DE,00000h ; LD BC,02000h   ; mantissa
EXX
LD HL,0FCF2h ; CALL 00610h
```

`y := 4.0` uses exponent `00083h`, mantissa 0.

## Binary operators

Load the left operand, PUSH BC/DE/HL, load the right
operand, EXX, POP HL/DE/BC, CALL the operator, EXX:

```asm
; z := x * y
LD HL,0FCF2h ; CALL 0056Bh      ; x
PUSH BC ; PUSH DE ; PUSH HL
LD HL,0FCECh ; CALL 0056Bh      ; y
EXX ; POP HL ; POP DE ; POP BC
CALL 00A36h                     ; multiply
EXX
LD HL,0FCE6h ; CALL 00610h      ; store into z
```

Operators: `+` `00A25h`, `-` `00A2Eh` (real_sub, VERIFIED-BINARY
from `OPSREAL.PAS`), `*` `00A36h`, `/` `00A3Bh`. Integer `/`
converts each operand with `01044h` (`int_to_real`) then divides
(VERIFIED-BINARY from `OPSIDIV.PAS`).

## `writeln(real)`

```asm
CALL 014DCh           ; prologue
PUSH BC ; PUSH DE ; PUSH HL
LD HL,00012h ; PUSH HL   ; width 18
LD HL,0FFFFh           ; precision -1 (default)
CALL 017A9h            ; write real
CALL 017FDh ; CALL 01E2Ah
```

## Real functions (VERIFIED-BINARY, `REALIO.PAS`)

Load the operand with `0056Bh`, call the function, then
the standard `writeln(real)` path. Input `2.5` gave:
`sqr` `6.2500000000E+00`, `exp` `1.2182493961E+01`,
`ln` `9.1629073187E-01`, `sin` `5.9847214410E-01`,
`cos` `-8.0114361555E-01`.

| Function | Routine |
|---|---|
| `sqr` | `00A33h` |
| `exp` | `00DF2h` |
| `ln` | `00D67h` |
| `sin` | `00CC3h` |
| `cos` | `00CBBh` |

## Mixed integer/real comparisons (VERIFIED-BINARY, `MIXED.PAS`)

The integer operand is converted with `CALL 01044h`
(`int_to_real`, see `REALINT.PAS`) into the alternate bank,
then the real comparison routine runs (`<` `00728h`, `=`
`006C7h`, `>` `00715h`, `<=` `00701h`). Run-verified: all
four of `3 < 3.5`, `3 = 3.0`, `4 > 3.5`, `2 <= 2.0` are
`TRUE`.

## Real comparisons (VERIFIED-BINARY, `REALIO.PAS`)

Same operand pattern as binary operators, then a call
returning the boolean in bit 0 of L, tested with
`BIT 0,L / JP Z`: `>` `00715h`, `=` `006C7h`.

## `readln(real)` (VERIFIED-BINARY, `REALIO.PAS`)

```asm
LD HL,<addr> ; CALL 0150Ch   ; select input file
CALL 016A2h                  ; read real
CALL 01E2Ah
```

Untested: `{$A+}` alternate-bank paths, real `<`/`<=`/
`>=`/`<>`, `arctan`, `trunc`/`round`.

## Comparisons and functions (VERIFIED-BINARY, `REALCMP.PAS`, `MATHFN.PAS`)

Real comparisons use the same pattern as integer comparisons
(result in bit 0 of L, tested with `BIT 0,L / JP Z`):

| Operator | Routine |
|---|---|
| `=`  | `006C7h` (`real_eq`) |
| `<>` | `006DAh` (`real_ne`) |
| `<`  | `00728h` (`real_lt`) |
| `<=` | `00701h` (`real_le`) |
| `>`  | `00715h` (`real_gt`) |
| `>=` | `006EDh` (`real_ge`) |

All real functions take the operand in the alternate bank
(loaded with `0056Bh`):

| Function | Routine | Return |
|---|---|---|
| `arctan` | `00E82h` | real |
| `abs`    | `00A2Eh` + `res 7,b` | real — no separate routine: subtract then clear the sign bit (VERIFIED-BINARY, `MATHFN`) |
| `sqrt`   | `00C82h` | real |
| `frac`   | `00C70h` | real |
| `int`    | `00C39h` | real |
| `trunc`  | `0101Ah` | integer |
| `round`  | `0100Ch` | integer |

There is no `tan` (Error 45); use `sin`/`cos` ratios.

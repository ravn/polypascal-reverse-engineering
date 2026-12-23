# Integer comparisons and IF (VERIFIED-BINARY)

Specimen: `samples/source/COMPARE.PAS` (`a := 5; b := 3;`
then one `if ... then writeln(k) else writeln(0)` per
operator). Runtime-verified output: `0, 2, 0, 4, 0, 6`
(CRLF), confirming the mapping below.

Every comparison uses the same operand pattern as the
arithmetic operators (left operand `PUSH HL`, right operand
loaded into HL, `POP DE`), then one runtime call that
returns the boolean result in **bit 0 of L**:

```asm
LD HL,(a) ; PUSH HL ; LD HL,(b) ; POP DE
CALL <cmp>      ; result in bit 0 of L
BIT 0,L ; JP Z,<else>
... then-branch ...
JP <past else>
... else-branch ...
```

| Operator | Runtime call |
|---|---|
| `=` | `006BEh` |
| `>` | `0070Bh` |
| `<` | `0071Fh` |
| `<>` | `006D1h` |
| `<=` | `006F7h` |
| `>=` | `006E4h` |

Notes:

- The `JP Z` goes to the else branch; the then-branch ends
  with a `JP` over the else branch. The last `if` in a block
  omits the jump-over (else falls through to the exit `JP`).
- `BIT 0,L` is the boolean test throughout; the same shape
  should be expected for `and`/`or`/`not` (untested).
- Literal `writeln(k)` follows the integer pattern in
  `analysis/integer-ops.md` (`LD HL,k ; PUSH HL ; LD HL,0 ;
  CALL 01756h ; CALL 017FDh ; CALL 01E2Ah`).

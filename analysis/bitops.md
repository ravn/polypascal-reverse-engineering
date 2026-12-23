# Bit operations (VERIFIED-BINARY)

Specimen: `samples/source/BITS.PAS` — `shl`, `shr`,
`odd`, `not`. Runtime-verified output: `12`, `1`,
`TRUE`, `FALSE`.

## `shl` / `shr`

Same operand pattern as arithmetic (left operand
`PUSH HL`, right operand in HL, `POP DE`), then a
call: `shl` `0078Ah`, `shr` `00792h`.

## `and` / `or` / `exor` (VERIFIED-BINARY, `BITLOGIC.PAS`)

Fully inlined — no runtime call. Same operand pattern
(left `PUSH HL`, right in HL, `POP DE`), then byte-wise
operation on H and L:

```asm
LD HL,(x) ; PUSH HL ; LD HL,(y) ; POP DE
LD A,H ; AND D ; LD H,A     ; (OR D / XOR D for or/exor)
LD A,L ; AND E ; LD L,A
```

Hex constants (`$FF00`) load as the 16-bit value directly;
results are signed 16-bit (`$FF0F` prints as `-241`).
The exclusive-or operator is spelled `EXOR` (DOCUMENTED
reserved word); `xor` gives Error 63.

## `odd(x)`

```asm
LD HL,(<addr>) ; CALL 007C7h   ; result in HL (0/1)
```

## `not`

Inlined, no call:

```asm
LD HL,00001h          ; operand
LD A,L ; XOR 001h ; LD L,A
```

Boolean `not` only toggles bit 0 of L. Integer `not` is the
full 16-bit complement: `CPL` of L and H (see
`integer-ops.md`, `UNARY.PAS`).

## Boolean `and` / `or` / `exor` and comparisons (VERIFIED-BINARY, `BOOLLOG.PAS`)

Boolean operands use the identical inlined byte-wise pattern
as integer logic (only the low byte is meaningful), then the
boolean write path (`CALL 017BBh`). Boolean comparisons
reuse the integer comparison routines (`<` `0071Fh`, `=`
`006BEh`, `>=` `006E4h`) with boolean values loaded as
0/1 words. Run-verified: `FALSE, TRUE, TRUE, TRUE, FALSE, TRUE`.

# Integer operations — verified patterns (V3.10)

Specimen: `samples/source/ARITH.PAS` (`a := 3; b := 4; r := a + b;
writeln(r)`) compiled to `work/arith.com`, user code `0x1F01-0x1F49`.
All below is VERIFIED-BINARY from that disassembly.

## Static allocation (confirms DOCUMENTED ch. 23/24.2)

Variables declared `a, b, r` land at `0FC76h`, `0FC74h`,
`0FC72h` — allocated downward from the top of the data area, in
reverse declaration order. No stack frames for globals.

## Assignment of a literal

```asm
LD HL,0003h
LD (0FC76h),HL        ; a := 3
```

## Addition of two variables

```asm
LD HL,(0FC76h)        ; left operand a
PUSH HL
LD HL,(0FC74h)        ; right operand b
POP DE
ADD HL,DE
LD (0FC72h),HL        ; r := a + b
```

Pattern: left operand is `PUSH`ed, right operand loaded into
HL, left operand restored into DE, `ADD HL,DE`, result in HL.

## `writeln(r)` of one integer

```asm
LD HL,(0FC72h)
CALL 014DCh
PUSH HL
LD HL,0000h
CALL 01756h
CALL 017FDh
CALL 01E2Ah
JP  1EEBh
```

The runtime call sequence is not yet named (see
`analysis/runtime-routines.md`); isolate with a `writeln(42)`
literal specimen next, then `writeln` of two values, then
`write` (no newline) to separate the newline call.

## Subtraction, multiplication, division, mod (SUBDIV.PAS)

Specimen: `samples/source/SUBDIV.PAS` (`a:=7; b:=3; writeln` of
`a-b`, `a*b`, `a div b`, `a mod b`), user code `0x1F01-0x1F97`.
All four share the operand pattern from addition (left operand
`PUSH`ed, right in HL, left restored to DE); only the operator
step differs:

- `a - b`: `EX DE,HL / OR A / SBC HL,DE` — clear carry, then
  subtract (left becomes HL, right becomes DE).
- `a * b`: `CALL 00734h` (runtime multiply, HL x DE -> HL).
  Routine structure (VERIFIED-BINARY, disassembled from the
  prefix): shift-and-add loop — BC = one operand, HL
  accumulator, 8 iterations for a positive multiplier,
  16 for a negative one (sign handled by the 0x10/0x08
  initialiser). T-state cost ~430 for the 8-iteration
  case, so a `{$S-}` multi-dimensional index costs
  ~465 T-states (DEC + LD DE,imm + CALL + routine)
  vs ~111 T-states for the `{$S+}` inline
  shift-and-add decomposition of the same constant
  stride (stride 30: 4x `ADD HL,HL`, 3x `PUSH HL`,
  4x `POP DE`, 4x `ADD HL,DE`) — about 4x faster,
  ~355 T-states saved per index computation. Estimate
  from instruction timings, not a runtime benchmark;
  see `analysis/arrays.md` for the `{$S}` trigger.
- `a div b`: `CALL 0074Eh` (runtime divide).
- `a mod b`: `CALL 0077Fh` (runtime remainder).

The `writeln` sequence after each is identical to `ARITH`:
`CALL 014DCh / PUSH HL / LD HL,0 / CALL 01756h / CALL 017FDh /
CALL 01E2Ah`.

## Unary minus and integer `not` (VERIFIED-BINARY, `UNARY.PAS`)

Unary minus on a variable is inlined two's complement
(`CPL` both bytes, `INC HL`); on a literal the compiler folds
the constant (`a := -5` -> `LD HL,0FFFBh`). Integer `not`
(manual 5.1.2) is inlined `CPL` of both bytes only:
`not $23A5` -> `$DC5A` (-9126). No runtime call either way.
Run-verified: `-5, 5, -2.5, -1, -9126`.

## To test next (TODO section C)

`01_integer_assignment` (done), `03_add_sub` (done), `04_mul_div`
(done). Next: `05_compare_if`, `07_while`, `09_for`, then
unary minus, comparisons as values, `shl`/`shr`/`and`/`or`/`xor`
(bit ops, DOCUMENTED as PolyPascal extensions), and byte/char
arithmetic.

# Sets (VERIFIED-BINARY)

Specimen: `samples/source/SET.PAS` — `set of 'a'..'z'`
and `set of 0..31`; assignments and `in` tests.
Runtime-verified output: `TRUE`, `FALSE`, `TRUE`,
`FALSE`.

Sets occupy a byte array (max 32 bytes DOCUMENTED);
here both variables are 4 bytes (`s` at `FCF4h`,
`t` at `FCF0h`).

## Assignment from a list

```asm
; s := ['a', 'c', 'z']
CALL 005C0h            ; clear the set accumulator
LD HL,00061h ; CALL 005D0h   ; 'a'
LD HL,00063h ; CALL 005D0h   ; 'c'
LD HL,0007Ah ; CALL 005D0h   ; 'z'
LD BC,00C04h           ; descriptor: B=byte offset, C=byte count
LD HL,0FCF4h
CALL 00651h            ; store accumulator into the variable
```

## Membership test (`'a' in s`)

```asm
LD HL,00061h ; PUSH HL
LD HL,0FCF4h ; LD BC,00C04h
CALL 0059Ch            ; bit test
CALL 01390h            ; result -> boolean in L bit 0
; then the standard boolean writeln path (017BBh)
```

## Descriptor packing (VERIFIED-BINARY, decoded from the prefix)

`BC` = **(B = byte offset, C = byte count)** of the set
within the 32-byte accumulator: `B = base >> 3` (byte
index of the lowest element), `C` = number of bytes the
type's range spans. `'a'..'z'`: base 97, 97 >> 3 = 12,
26 elements -> 4 bytes -> `00C04h`. `0..31`: base 0,
32 elements -> 4 bytes -> `00004h`.

## Accumulator contract (VERIFIED-BINARY, decoded from the prefix)

The accumulator is a fixed **32-byte block at `SP-0x20`**;
`005C0h` (clear) and `0059Ch` (load) push SP down by
`0x20` (`LD HL,0FFE0h; ADD HL,SP; LD SP,HL`) so the block
starts at SP. `0059Ch` (HL = variable address, BC =
descriptor): the `djnz` zero loop pre-zeroes the first
B bytes and drives B to 0, so `LDIR` copies exactly C
bytes from the variable to accumulator offset B; then
`LD A,0x20; SUB B; SUB C` zero-fills the remainder, so
the accumulator is always 32 bytes. `00651h` (store)
copies C bytes from `SP+B` to the variable and restores
SP with `+0x20`. `005D0h` (add element) and `005DAh`
(fill range) reach the accumulator through `005F9h`,
which computes `value >> 3` (`AND 0xF8; RRCA x3`) and
adds 2 for the `CALL` return address on the stack.
Worked example: `'a'..'z'` -> descriptor `00C04h`, i.e.
12 zero bytes, 4 copied bytes, 16 zero bytes.

## Set operators (VERIFIED-BINARY, `SETOPS.PAS`)

Only three operators exist (DOCUMENTED, manual ch. 11.2.2):
`*` intersection, `+` union, `-` difference. There is no
symmetric difference `@` — `c := a @ b` gives Error 59.
Each binary operator loads both operands with `0059Ch`,
combines, then stores with `00651h`:

| Op | Routine | Specimen output |
|---|---|---|
| `+` | `01359h` `set_union` | `a=[1,2,3,5] + b=[2,3,4]` → 1, 2, 4 all `TRUE` |
| `-` | `01367h` `set_difference` | `a - b` → 1 `TRUE`, 2 `FALSE`, 5 `TRUE` |
| `*` | `01374h` `set_intersection` | `a * b` → 2 `TRUE`, 1 `FALSE`, 4 `FALSE` |

Range construction `[1..3]`:

```asm
CALL 005C0h            ; set_clear_acc
LD HL,00001h           ; low bound
LD HL,00003h           ; high bound
CALL 005DAh            ; set_fill_range
LD BC,00004h; LD HL,addr; CALL 00651h   ; store
```

`0059Ch` (`set_load`) is used both here and in `in` tests,
where the value is `PUSH`ed before the call.

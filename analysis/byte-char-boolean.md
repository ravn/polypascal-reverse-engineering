# Byte, char and boolean (VERIFIED-BINARY)

Specimen: `samples/source/BYTECHAR.PAS` (compiled in memory,
`Code: 136 bytes (7C1A-7CA2)`, `Data: 11 bytes (FCF5-FD00)`).

Storage: 1 byte each, allocated top-down in reverse declaration
order: `b` at `FCF7h`, `c` at `FCF6h`, `f` at `FCF5h`.

Assignment of a literal is a range check followed by a byte
store — not a plain `LD (addr),A`:

```asm
; b := 200
LD HL,00C8h ; LD DE,0000h ; LD BC,0100h ; CALL 00695h
LD A,L ; LD (FCF7h),A
; c := 'A'  -- identical shape, BC=0100h
; f := true -- identical shape, BC=0002h
```

`CALL 00695h` takes the value in HL and a bound in BC
(`0100h` for byte/char, `0002h` for boolean — i.e. max+1);
the low byte of the result is stored. This is the `{$R+}`
range-check path for scalar assignment.

Reading a byte variable uses a word load plus zeroing:

```asm
LD HL,(FCF7h) ; LD H,000h
```

Then `writeln` of a scalar starts with the same prologue as
integer output (`CALL 014DCh`) and ends with
`CALL 017FDh ; CALL 01E2Ah`, but the middle differs by type:

| Type | Middle sequence |
|---|---|
| integer | `PUSH HL ; LD HL,0 ; CALL 01756h` |
| byte | same as integer |
| char | `CALL 01752h` (no PUSH/LD HL,0) |
| boolean | `PUSH HL ; LD HL,0 ; CALL 017BBh` |

So `01756h` = write integer, `01752h` = write char,
`017BBh` = write boolean (all unnamed, see
`analysis/runtime-routines.md`). `017FDh` and `01E2Ah` are
shared by all scalar `writeln` paths.

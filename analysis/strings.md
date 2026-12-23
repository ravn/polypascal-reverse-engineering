# Strings (VERIFIED-BINARY)

Specimen: `samples/source/STR.PAS` — `s : string[10]`,
`s := 'hello'`, `writeln(s)`, `writeln('world')`.
Run-verified output: `hello`, `world`.

A string literal is embedded in the code stream as a
length byte followed by the characters (the DOCUMENTED
"byte 0 = current length" format), preceded by a setup
call. z80dasm misdecodes the length byte as an
instruction — decode these regions from raw bytes.

## Assignment `s := 'hello'` (`s` at `FCEDh`)

```asm
CALL 058Ch            ; setup: literal follows
05 'h' 'e' 'l' 'l' 'o'   ; length byte + chars, in code
LD B,000Ah            ; max length of the variable
LD HL,0FCEDh
CALL 0621h            ; copy literal into the variable
LD HL,0FCEDh
CALL 0579h
```

## `writeln(s)`

```asm
CALL 014DCh           ; writeln prologue (as before)
LD HL,0000h
CALL 017DAh           ; write string variable
CALL 017FDh ; CALL 01E2Ah
```

## `writeln('world')`

```asm
CALL 014DCh
CALL 017EAh           ; setup: literal follows
05 'w' 'o' 'r' 'l' 'd'   ; length byte + chars, in code
CALL 017FDh ; CALL 01E2Ah
```

Notes:

- `string[10]` occupies 11 bytes (`FCEDh..FCF7h`);
  the remaining Data bytes are the work area at the
  top of the segment.
- `017EAh` (print literal) and `058Ch` (copy literal)
  both precede the embedded length+chars block; the
  exact register contract of `0621h`/`0579h`/`017DAh`
  is not yet decoded.
- Dynamic strings and `{$V-}` are not yet tested.

# File I/O: text files (VERIFIED-BINARY)

Specimens: `samples/source/FIOW.PAS` (writer) and
`samples/source/FIO.PAS` (reader). Round-trip verified:
`TEST.TXT` on disk is `hello\n42\n` (LF only), and the
reader prints `hello` and `42`.

A `text` variable occupies a large descriptor (184–207
Data bytes including work area). PolyPascal uses the
two-step `assign(f, name)` then `rewrite(f)`/`reset(f)`
form; the one-argument `rewrite(f, name)` form is
rejected (Error 63).

Every file operation ends with `CALL 01E2Ah` (error
check). The filename literal is embedded in the code
stream as length byte + characters (see
`analysis/strings.md`).

## Writer

```asm
assign(f, 'TEST.TXT')
  LD HL,<addr> ; PUSH HL
  CALL 058Ch
  <09 'T' 'E' 'S' 'T' '.' 'T' 'X' 'T'>   ; in code
  CALL 013B0h ; CALL 01E2Ah

rewrite(f)   : LD HL,<addr> ; CALL 0143Fh ; CALL 01E2Ah

writeln(f, 'hello')
  LD HL,<addr> ; CALL 014FBh    ; select output file
  CALL 017EAh ; <05 'hello'> ; CALL 017FDh ; CALL 01E2Ah

writeln(f, 42)
  LD HL,<addr> ; CALL 014FBh
  LD HL,0002Ah ; PUSH HL ; LD HL,00000h
  CALL 01756h ; CALL 017FDh ; CALL 01E2Ah

close(f)     : LD HL,<addr> ; CALL 014AAh ; CALL 01E2Ah
```

## Reader

```asm
reset(f)     : LD HL,<addr> ; CALL 01440h ; CALL 01E2Ah

readln(f, s) : LD HL,<addr> ; CALL 014EAh   ; select input file
               LD HL,<addr of s> ; LD B,0014h (max length)
               CALL 016BEh ; CALL 016DBh ; CALL 01E2Ah

readln(f, i) : LD HL,<addr> ; CALL 014EAh
               LD HL,<addr of i> ; CALL 0167Eh
               CALL 016DBh ; CALL 01E2Ah

close(f)     : LD HL,<addr> ; CALL 014AAh ; CALL 01E2Ah
```

`016DBh` is the readln line-skip after the value read.

## Typed files (VERIFIED-BINARY, `TYPEDF.PAS`)

`file of integer` round-trip (`10`, `20`, `30`) verified.
Typed files use a separate routine family from text
files (the HEXDUMP addresses `01AA0h`/`01DFAh`/`01AE0h`
are *not* typed-file routines — they belong to the
untyped-file path HEXDUMP uses):

```asm
assign(f, name) : PUSH HL ; CALL 0058Ch ; <embedded name>
                  CALL 013B1h
rewrite(f)      : LD HL,<addr> ; LD DE,<record size> ; CALL 01840h
reset(f)        : LD HL,<addr> ; LD DE,<record size> ; CALL 01841h
close(f)        : LD HL,<addr> ; CALL 018AAh
write(f, x)     : LD HL,<addr> ; CALL 018D4h ; LD HL,<addr of x> ; CALL 0190Ch
read(f, x)      : LD HL,<addr> ; CALL 018D4h ; LD HL,<addr of x> ; CALL 018E6h
eof(f)          : LD HL,<addr> ; CALL 01A79h   ; result in bit 0 of L
```

`018D4h` (`typed_select`) is shared by `read` and
`write`; every operation still ends with `CALL 01E2Ah`.
Untested: `{$I-}` (done — see `flags.md`), `read`
without `ln`, `eoln`, untyped files (`blockread` /
`blockwrite`).

## `eof` on text files (VERIFIED-BINARY, `EOFDBG.PAS`)

`eof(f)` in condition form: `LD HL,<addr of f>; CALL 01816h`
(`text_eof`); result in bit 0 of L. Verified `FALSE` before
`readln`, `TRUE` after. The value form `writeln(eof(f))`
printed nothing in V3.10 (unverified quirk — use the
condition form).

## `chdir` — MS-DOS only

DOCUMENTED (manual ch. 13, printed p. 74; App. A): `chdir(s)`
is marked "Kun MS-DOS versionen". CP/M-80 has no subdirectories,
so `chdir` does not exist on CP/M-80. Same for `mkdir`, `rmdir`,
`gedir`, `append`, `chain`, `execute`, `truncate`, `position`,
`longpos`, `longlen` in the manual's file list.

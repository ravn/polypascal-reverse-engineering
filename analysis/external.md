# EXTERNAL subroutines (compile-verified only)

Specimen: `samples/source/EXT.PAS` — `procedure
extproc(a, b : integer); EXTERNAL $F000;` and
`function extfunc : integer; EXTERNAL $F003;`.

**Not run-verified**: nothing exists at `$F000` in
this environment; the owner is responsible for the
target existing (DOCUMENTED ch. 15.10).

## Code generation

Parameters are pushed left-to-right exactly as for a
normal procedure, then a direct `CALL` to the given
address. There is no save/restore call (`00547h` /
`00561h`), no parameter-slot setup, and no stack
cleanup — the external routine must `POP` its
parameters and `RET`. A function result is returned
in HL, like a normal function:

```asm
extproc(1, 2) : LD HL,00001h ; PUSH HL
                LD HL,00002h ; PUSH HL
                CALL 0F000h
extfunc()     : CALL 0F003h ; LD (x),HL
```

There is no `{$code}` segment directive for
PolyPascal-80 in the manual (ch. 15.10: CP/M-80
EXTERNAL takes an integer address constant; the
file-based form is PolyPascal-86 only).

## `bdos` / `bios` (VERIFIED-BINARY, `BDOSIO.PAS`, `BIOSIO.PAS`)

`bdos(2, 65)` printed `A`; `bdos(25)` returned `0`
(current drive). The call is generated inline, no
runtime routine:

```asm
; bdos(2, 65)
LD HL,00002h ; PUSH HL      ; function number
LD HL,00041h ; EX DE,HL     ; parameter -> DE
POP BC                     ; function -> C (low byte of BC)
CALL 00005h                ; BDOS entry
```

The function form stores the HL result. `bios` goes
through a runtime helper instead (it must compute
the entry address from the jump table at `0001h`):

```asm
; biosb(2)
LD HL,00002h ; PUSH HL ; POP DE
CALL 01DF3h                  ; bios_call: jump-table dispatch
LD L,A ; LD H,000h           ; biosb: result in A -> HL
```

`bios` (function, result in HL) and `bdosb` (result
in A) are the same patterns with the corresponding
register move; not separately specimen-tested.

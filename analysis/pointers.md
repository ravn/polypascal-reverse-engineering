# Pointers and the heap (VERIFIED-BINARY)

Specimen: `samples/source/PTR.PAS` — `new(p); p^ := 42;
writeln(p^); mark(m); new(q); q^ := 7; writeln(q^);
release(m)`. Runtime-verified output: `42`, `7`.

PolyPascal-80 has **no `dispose`** (Error 60, unknown
identifier; manual ch. 14 lists only `new`, `allocate`,
`mark`, `release`). `mark`/`release` take a pointer
variable, not an integer (Error 88 otherwise).

## Routines

```asm
new(p)      : LD HL,<addr of p> ; LD DE,00002h ; CALL 01CDFh
mark(m)     : LD HL,<addr of m> ; CALL 01CFCh
release(m)  : LD HL,<addr of m> ; CALL 01D02h
```

`new` takes the address of the pointer variable in HL and
the allocation size in DE (`2` for `^integer`); the
runtime stores the heap address through HL. `mark` /
`release` take the address of the pointer variable that
holds the heap pointer.

## Dereferencing

`p^` loads/stores through the pointer value in the
variable, exactly like a VAR parameter (see
`analysis/procedures.md`):

```asm
; p^ := 42
LD HL,0002Ah ; EX DE,HL
LD HL,(0FCF6h)          ; pointer value
LD (HL),E ; INC HL ; LD (HL),D
```

This confirms the heap is a stack (manual ch. 23):
`new` bumps the heap pointer, `mark`/`release` save and
restore it. Heap handling is deliberately simple
compared with Standard Pascal (CONFIRMED-BY-OWNER):
no per-object freeing and no free list — only the
stack discipline of `new`/`allocate` + `mark`/`release`.

## `allocate(p, n)` (VERIFIED-BINARY, `ALLOC.PAS`)

Same routine as `new` (`01CDFh`), with DE = byte count
(manual ch. 14: `n` is a number of *bytes*, not elements):

```asm
LD HL,0FCF6h      ; address of p
PUSH HL
LD HL,00003h      ; n = 3 bytes
EX DE,HL ; POP HL
CALL 01CDFh       ; heap_alloc
```

`allocate(p, 2)` in the same specimen likewise gives
DE = 2. `release` restores the heap pointer only — it
does not restore the pointer variable's value.

# WHILE and REPEAT (VERIFIED-BINARY)

Specimen: `samples/source/WHILE.PAS` — `while i <= 5 do ...`
then `repeat ... until i < 8`. Runtime-verified output:
`1 2 3 4 5 10 9 8`.

Both use the comparison pattern from
`analysis/comparisons.md` (runtime call, result in bit 0
of L, `BIT 0,L`). Only the jump structure differs.

## WHILE

```asm
; condition (re-evaluated each pass)
<load i, compare with 5> ; CALL 006F7h ; BIT 0,L
JP Z,<past body>          ; condition false -> exit loop
<body>
JP <condition>            ; back to condition
```

## REPEAT

```asm
<body>                    ; executed first, unconditionally
; condition
<load i, compare with 8> ; CALL 0071Fh ; BIT 0,L
JP Z,<body>               ; condition false -> repeat body
<next statement>
```

So `while` is condition-then-jump-out; `repeat` is
body-then-jump-back-on-false. No runtime calls are involved
in either — only the comparison routines.

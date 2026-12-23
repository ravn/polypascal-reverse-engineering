# FOR ... TO / DOWNTO (VERIFIED-BINARY)

Specimen: `samples/source/FOR.PAS` — `for i := 1 to 5` and
`for i := 10 downto 8`. Runtime-verified output:
`1 2 3 4 5 10 9 8`.

## TO

```asm
LD HL,<start> ; PUSH HL ; LD HL,<end> ; POP DE
CALL 006A5h          ; HL := start, DE := end - start
LD A,D ; OR E ; JP Z,<past loop>   ; DE == 0 -> skip loop
loop:
PUSH DE              ; remaining count on CPU stack
LD (<i>),HL          ; current value
<body>
LD HL,(<i>) ; INC HL ; POP DE ; DEC DE
JP <LD A,D test>     ; loop while DE != 0
```

## DOWNTO

Identical shape, but `CALL 006B5h` (DE := start - end)
and `DEC HL` instead of `INC HL` in the step.

Notes:

- Confirms the DOCUMENTED claim (manual ch. 23) that an
  active FOR uses 2 bytes on the CPU stack — the `DE`
  countdown is `PUSH DE`/`POP DE` around each iteration.
- `006A5h`/`006B5h` are setup routines, not subtraction
  alone: they deliver HL = initial value and DE = trip
  count - 1.
- The `LD A,D ; OR E ; JP Z` test is the loop guard in
  both directions; a zero-trip loop is skipped entirely.

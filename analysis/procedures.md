# Procedures without arguments (VERIFIED-BINARY)

Specimen: `samples/source/PROC0.PAS` — `procedure greet`
called twice. Runtime-verified output: `hi`, `hi`.

Structure:

- The main body is reached by an initial `JP <main body>`
  over the procedure definitions.
- A call is a plain `CALL <procedure address>`.
- With `{$A-}` (default), a parameterless procedure has a
  save/restore pair around its body:

```asm
; entry
LD BC,00008h ; LD HL,0FCF0h ; CALL 00547h   ; save work area
<body>
; exit (tail jump, not RET)
LD BC,00008h ; LD DE,0FCF0h ; JP 00561h     ; restore + return
```

HL/DE point at the data area start (`FCF0h` here) and
BC = 8 is the work-area size in this specimen. This matches
the DOCUMENTED `{$A-}` behaviour (manual ch. 23): recursive
procedures copy the work area to the procedure stack on
entry and back on exit. `00547h`/`00561h` are unnamed.

No parameter POPs appear (none exist); the DOCUMENTED
callee-POP convention applies only when parameters exist —
to be tested by `11_procedure_params`.

The string literal `writeln('hi')` inside the body embeds
the bytes `68 69` in the code stream after a
`CALL 017EAh` / `LD (BC),A` sequence; that path belongs
to `16_string` and is not yet decoded.

## Value and VAR parameters (VERIFIED-BINARY)

Specimen: `samples/source/PROCP.PAS` — `showinc(a : integer;
var b : integer)`, called as `showinc(10, g)`. Runtime-
verified output: `10 6`.

Caller pushes parameters left-to-right (value first, then
the VAR address), then `CALL`:

```asm
LD HL,0000Ah ; PUSH HL      ; value a
LD HL,0FCF6h ; PUSH HL      ; VAR b = address of g
CALL <showinc>
```

Callee, after the `00547h` save, pops in reverse — return
address into IY, then the parameters into static slots:

```asm
POP IY
POP HL ; LD (0FCF2h),HL     ; VAR address slot
POP HL ; LD (0FCF4h),HL     ; value slot
PUSH IY
```

The slots sit directly above the work area (BC=12 bytes,
`FCEAh..FCF1h`), globals above them (`g` at `FCF6h`).

- Value parameters are read with a plain `LD HL,(slot)`.
- VAR parameters are dereferenced through the pointer in
  the slot: `LD HL,(slot)` then `LD E,(HL); INC HL;
  LD D,(HL)` to load, and `LD (HL),E; INC HL; LD (HL),D`
  to store. This confirms the DOCUMENTED ABI (ch. 23.4):
  callee POPs, return address on top, VAR = one 16-bit
  address word.

## Functions returning integer (VERIFIED-BINARY)

Specimen: `samples/source/FUNC.PAS` — `double(x : integer)
: integer`. Runtime-verified output: `42`.

- The function name is an ordinary static slot in the
  work area (`FCF6h` here); `double := x * 2` stores the
  computed value there.
- Exit sequence differs from a procedure: the result is
  loaded and `EXX` swaps register banks before
  `JP 00561h` (restore + return). The caller then stores
  HL directly with no EXX of its own — presumably
  `00561h` leaves the value in the caller's HL.
- Work-area layout: BC bytes starting at HL (12 bytes,
  `FCECh` here); parameter and result slots live inside
  it, globals below it (`r` at `FCEAh`).

## Local variables and `{$A+}` vs `{$A-}` (VERIFIED-BINARY)

Specimens: `samples/source/LOCAL.PAS` (default) and
`LOCALA.PAS` (`{$A+}`), both `t := 40; t := t + 2; writeln(t)`.
Runtime-verified output: `42` each.

Both allocate the local statically at the same absolute
address (`FCEEh`, the work-area base). The difference is
only the frame handling:

- `{$A-}`: entry `CALL 00547h` (BC=10), exit
  `LD BC,10 ; LD DE,base ; JP 00561h` — work area saved
  and restored, recursion-safe. 90 bytes of code.
- `{$A+}`: no save/restore at all; exit is a plain `RET`.
  73 bytes of code — 17 bytes shorter for this specimen.

So `{$A+}` only drops the work-area copy; locals stay
statically allocated either way (no stack frames).

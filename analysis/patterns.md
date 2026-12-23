# Code-generation pattern catalogue

Scope: **CP/M-80 / Z80 only.** Patterns below are DOCUMENTED predictions from manual SW1402
(PolyPascal 3.11) to test against generated `.COM` files — not
verified yet. Once a specimen exists, record source, byte offsets,
disassembly, masked signature, and confidence per entry.

## P1. Callee-pop prologue (ch. 23.4, pp. 158-161)

Subprogram entry POPs the return address, then POPs parameters in
reverse push order, then PUSHes the return address back. Parameter
bytes: scalars 2 (POP HL/DE/BC), `real` 6 (three words), strings
length-prefixed from SP, sets 32 bytes, `VAR`/array/record one
address word. Confirm actual register allocation and push order.

## P2. Static local variables (ch. 23 intro, p. 147)

No stack frame for locals: absolute addressing everywhere. A
subprogram's locals are fixed addresses; only the CPU stack holds
intermediates, parameters, and FOR-loop state (2 bytes per active
FOR, ch. 24.2 p. 166).

## P3. `{$A-}` recursion vs `{$A+}` absolute (ch. 15.7; ch. 24.2)

`{$A-}` subprograms copy their whole work area to the procedure
stack on entry and back before return. `{$A+}` code has no such
copy and must not recurse. Distinguishing these two prologues is a
key signature.

## P4. `real` representation (ch. 23.1.2, p. 148)

6 bytes: exponent first (offset $80), then 40-bit mantissa LSB
first, sign/normalisation in bit 7 of the last byte. `real`
operations use the alternate register bank (ch. 25.2, p. 171).

## P5. FIB access (ch. 23.1.5, p. 153)

File operations read/write the 176-byte FIB at +0 flag, +1 char
buffer, +2/+3 buffer index, +4/+5 record count, +6/+7 record
length, +8/+9 record number, +12..+47 FCB, +48..+175 buffer.

## P6. Typed-file header (ch. 23.2.3.2, p. 155)

First 4 bytes of a typed file on CP/M: element count, element
length (both LSB first); data follows immediately.

## P7. Ctrl-C checks (ch. 17.2, p. 128)

`{$U+}` code periodically executes `RST 38H`; `{$U-}` (default)
does not. A `RST 38H` sighting predicts `{$U+}` compilation.

## P8. `bdos`/`bios` calls (ch. 21.2, pp. 140-141)

`bdos(f,p)`: f->C, p->DE, `CALL 5`. `bios(f,p)`: address =
(word at 1) + 3*f, p->BC. Function forms read HL / A on return.

## P9. Interrupt procedures (ch. 25.2, pp. 171-173)

`{$A+}`, no parameters, `CODE` PUSH block at start and POP block
plus EI ($FB) or RETI ($ED,$4D) at end. No standard I/O, no
BDOS/BIOS calls inside.

## P10. Set stack temporaries (ch. 23.4.2.4, p. 160)

A set value parameter occupies exactly 32 bytes on the stack even
though storage is compressed to `(max DIV 8)-(min DIV 8)+1` bytes
(ch. 23.1.4, pp. 149-150).

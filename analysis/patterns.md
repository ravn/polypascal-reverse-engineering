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

Runtime cross-check (VERIFIED-BINARY, 2026-12-28): the register
model in the prefix matches ch. 23.1.2 exactly — L = exponent,
mantissa = (B|80h).CDE.H fixed-point with B.7 = sign (mirror of
@+5 bit 7) and H as shift-guard byte (REAL_LOAD 056Bh). Corollaries
that hold byte-level: exponent $00 == whole value 0 explains the
`exx / ld a,l / or a` zero tests (REAL_DIV 0A3Bh, r_0A50);
REAL_INT (0C39h) `sub 081h; jp c,CLEAR_REAL` matches 0.5 <= m < 1
(normalised hidden-bit mantissa): exp < $81 => |v| < 1 => integer
part 0; and its `cp 028h` bound = 40 = the 40-bit mantissa width
(exp >= $A8 => value already an integer). Not the ZX Spectrum
5-byte format (sign+exp byte first, explicit normalised mantissa).

**Lineage (DOCUMENTED, 2026-12-28):** the FP core is Math48
(Anders Hejlsberg / Blue Label Software, 1980) — seq-matched
instruction-for-instruction incl. bias `EXPN EQU 80H`; see
`analysis/math48-mapping.md` for the routine map (FPSUB/FPADD/
ADD1/SUB1/FPNEG/FPMUL/FPDIV/EXPSGN/ZERO/SRIGHT/RIGHT/SLEFT/LEFT/
ADDAC/SUBAC/CMPAC/CMP/CMP1/CMP2/COMSER/CALCS/GTNCIX/GETCIX).
Math48's serialisation was adapted: GETCIX byte order reversed to
PolyPascal's exponent-first layout.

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

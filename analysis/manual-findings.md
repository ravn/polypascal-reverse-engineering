# Manual findings (PolyPascal-80)

Scope: **CP/M-80 / Z80 only.** The manual covers PolyPascal-86
(CP/M-86, MS-DOS), Business and 8087 variants as well; all such
passages were excluded. Sections deliberately not mined: ch. 23.3
(-86 parameter transfer), ch. 24.1 (-86 memory), ch. 25.1 (-86
interrupts), ch. 21.1 (-86 `swint`), the MS-DOS examples in ch. 22,
and the Business BCD / 8087 `real` formats in ch. 23.1.2. The
6-byte `real`, scalar, string and set formats in ch. 23.1 are the
shared standard formats; only the pointer size differs (2 bytes
here, 4 in -86).

Source: SW1402 "PolyPascal 3.11 - Brugervejledning" (Regnecentralen,
rel. 1.2), from https://datamuseum.dk/bits/30003926. Local copy and
high-quality OCR: `docs/manuals/` (gitignored; see `hashes/manuals.json`).
**Everything below is DOCUMENTED for 3.11. The supplied binary is
V3.10 — verify every layout/ABI claim against generated `.COM` files
before treating it as binary fact.** Page numbers are the manual's
printed numbers (PDF page = printed page + 48). OCR may garble a
character; re-check the PDF image before quoting a byte value.

## Internal data formats (ch. 23, pp. 148-161)

- Scalars fitting in 0..255 (byte-range integers, boolean, `char`,
  sub-256 enumerations): 1 byte, ordinal value. Everything else
  scalar: 2 bytes, 16-bit two's complement, LSB first (p. 148).
- `real`: 6 bytes. Byte 0 = exponent (binary, offset `$80`; `$00` =
  whole value is 0). Bytes 1-5 = 40-bit unsigned mantissa, LSB first.
  Value = mantissa / 2^40 * 2^(exp-$80). Normalised: bit 7 of byte 5
  is always 1 and carries the sign (p. 148).
- Strings: max length + 1 bytes; byte 0 = current length, then the
  characters from the lowest address (p. 149).
- Sets: one bit per element, max 256 elements, so at most 32 bytes.
  Stored compressed by dropping statically-zero bytes only:
  `size = (max DIV 8) - (min DIV 8) + 1` bytes;
  `memaddr = addr + (e DIV 8) - (min DIV 8)`, `bitaddr = e MOD 8`
  (pp. 149-150).
- Pointers: 2 bytes, LSB first; `NIL` = address 0 (p. 154).
- Arrays: lowest index at lowest address; last dimension counted
  first. Records: first field at lowest address; variants all start
  at the same address (p. 154).
- Text files: lines end CR (13) / LF (10); file ends with SUB (26)
  (p. 155).
- Typed files on CP/M: first 4 bytes of the file are a header —
  element count (LSB, MSB), then element length (LSB, MSB); element
  data follows immediately (p. 155).
- File interface block (FIB), PolyPascal-80 (p. 153): +0 flag byte,
  +1 char buffer, +2..+3 buffer pointer (index 0..127 into buffer at
  +48), +4..+5 record count, +6..+7 record length, +8..+9 current
  record number, +10..+11 unused, +12..+47 CP/M FCB, +48..+175 file
  buffer. Flag byte: bits 0-3 file type (0 disk, 1-5 CON:/KBD:/LST:/
  AUX:/USR:), bit 4 buffer not read, bit 5 buffer not written /
  preloaded-char flag, bit 6 write allowed, bit 7 read allowed.
  Untyped-file FIBs are only 48 bytes (no buffer).

## Parameter transfer, PolyPascal-80 (ch. 23.4, pp. 158-161)

- Parameters go on the Z80 stack. The compiler PUSHes them before a
  call and POPs them at the start of the callee. External machine-code
  routines must POP their own parameters.
- At entry the return address is on top; parameters are below it (at
  higher addresses). To reach them, POP the return address first,
  POP the parameters, then PUSH the return address back.
- `VAR` parameter: one 16-bit word = address of the first byte of the
  actual parameter (p. 159).
- Value parameters: scalars (incl. boolean, `char`, enumerations) as
  16-bit words (MSB zero when byte-sized); `real` as three 16-bit
  words — POP order HL, DE, BC gives L=exponent, H..B = mantissa
  bytes 5..1 (p. 159); strings on top of the stack with length byte
  addressed by SP, characters at SP+1..SP+n (p. 159); sets always
  32 bytes on the stack (compressed only in storage) (p. 160);
  pointers as one 16-bit word; arrays and records are *not* PUSHed —
  only a 16-bit address word is passed (p. 160).
- Function results: scalars (except `real`) in HL (L = value, H = 0
  if byte-sized); `real` in BC, DE, HL (B..H = mantissa, most
  significant in B; L = exponent); strings on top of the stack as
  above; pointers in HL (pp. 160-161).
- Function return types: scalar, pointer, or string only (ch. 15.3,
  p. 105).

## Procedures and functions (ch. 15, pp. 100-118)

- Value parameters get a fresh local variable initialised from the
  actual; `VAR` parameters alias the actual's storage. Address
  calculations are done before the call. File variables must be
  `VAR` parameters (pp. 99-100).
- `{$A-}` (default at compiler start) generates recursive-capable
  code; `{$A+}` generates absolute code — faster and more compact —
  but the procedure must not call itself directly or indirectly
  (pp. 112-113). `{$K}` stack-overflow checks and `{$C}` I/O-abort
  checks have no effect on PolyPascal-80 (p. 113; p. 127).
- `EXTERNAL` in PolyPascal-80 is followed by an integer address
  constant; calls match ordinary procedures (p. 120).
- `OVERLAY` subprograms live in separate `.000`, `.001`, ... files
  and are loaded on demand into a reserved area in the main program;
  only for `PROGRAM`/`OBJECT` files run from CP/M, never via `RUN`
  (pp. 113-117).
- `randomize` seeds from the Z80 refresh register R (p. 103).
  `addr(v)` returns a variable's (or procedure's) address; `ptr(i)`
  converts integer to pointer; `size(v)` is in bytes (pp. 107-108).

## Storage allocation (ch. 23 intro, p. 147; ch. 24.2, pp. 164-167)

- PolyPascal-80 reserves space for variables from the top of memory
  downwards. All variables, main-program and subprogram, are
  statically allocated at fixed addresses for the whole run — unlike
  PolyPascal-86, whose locals are dynamic.
- Running program (file started from CP/M): `0000-00FF` CP/M +
  runtime work area; `0100-EOFR` runtime; `EOFR-SOFP` unused (user
  machine-code routines); `SOFP-EOFP` object code; `EOFP-BOFH`
  unused; heap `BOFH-` (grows up, via `hptr`); procedure stack
  `-BOFR` (via `rptr`); CPU stack `-BOFS` (via `sptr`); `BOFS-FTOP`
  unused; program variables `FTOP-PTOP`; `PTOP-LTOP` unused;
  `LTOP-FFFF` CP/M (p. 166).
- At startup: `hptr = EOFP` (BOFH), `sptr = FTOP` (BOFS),
  `rptr = BOFS - $400` (BOFR). Invariant that must hold:
  `hptr < rptr < sptr`. Each `new` and each recursive call checks
  `hptr < rptr`; CPU-stack overflow into the procedure stack is
  *never* checked (p. 167).
- Heap is a stack: `new` moves `hptr` up; `mark(v)` saves `hptr` in
  a pointer variable; `release(v)` restores it — only whole tails
  can be freed (ch. 14, pp. 94-96).
- `memavail` returns free bytes up to the top of free storage; if
  more than 32767 bytes are free it returns a negative integer and
  the true value is `65536.0 - memavail` (p. 96).
- An active `FOR` statement uses two bytes on the CPU stack (p. 166).

## In-line machine code and system calls (ch. 20-22)

- `CODE` statements may use all CPU registers in PolyPascal-80, but
  SP must be identical on entry and exit (p. 137). A `CODE` block can
  define a whole procedure (example: uppercase conversion, p. 137).
- `bdos(f,p)` / `bios(f,p)`: `f` -> C, `p` -> DE, then `CALL 5`
  (BDOS). `bios` routine address = (word at 1) + 3*f; `p` -> BC.
  Function forms return HL; `bdosb`/`biosb` return A (pp. 140-141).
- User I/O drivers: `const`, `conin`, `conout`, `lstout`, `auxout`,
  `auxin`, `usrout`, `usrin`; replaceable via the `csaddr`...`uiaddr`
  standard variables. CP/M versions use the BIOS (CONST, CONIN,
  CONOUT, LIST, PUNCH, READER). Drivers must be compiled `{$U-}`
  and `{$A+}`; drivers must not call `read`/`write` (pp. 143-146).

## Interrupts (ch. 25.2, pp. 171-173)

- Generated code and the runtime are fully interruptible.
  Interrupt procedures must be compiled `{$A+}` (absolute), take no
  parameters, and save/restore every register they use with `CODE`
  statements; end with EI (`$FB`) or RETI (`$ED,$4D`) for
  daisy-chained interrupts instead of the generated RET.
- Register usage of generated code: scalar operations use only AF,
  BC, DE, HL; other operations also IX and IY; `real` operations
  additionally use the alternate register bank.
- No standard I/O procedures and no BDOS/BIOS calls inside interrupt
  procedures (not re-entrant). RST 0 (addresses 0-7) and the NMI
  area around `$66` are CP/M territory. Ctrl-C checks during
  execution use `RST 38H` in `{$U+}` mode (ch. 17, p. 128).
- `{$U-}` is the startup default (not interruptible during execution);
  `{$U+}` inserts periodic Ctrl-C checks, noticeably slower
  (pp. 127-128).

## Program chaining (ch. 19, pp. 131-132)

- `execute(f)` loads and starts a `.COM` program file; `chain(f)`
  activates an `.OBJ` file produced by `OBJECT` (no runtime in it).
  Data transfer between chained programs via shared global variables
  (declared first in both, same memory size) or `AT`-addressed
  variables.

## Other notes

- The manual's chapter numbering: 23 formats, 24 memory, 25
  interrupts, 26 version differences (printed pp. 147-176). PolyFile
  is a separate product covered in the manual's later part; do not
  conflate it with PolyPascal-80 runtime behaviour.
- `exit` returns from the current block/subroutine; `halt` stops
  the program. `move(s,d,n)` copies n bytes; `fill(d,n,p)` fills
  (ch. 15.2.2, p. 103).

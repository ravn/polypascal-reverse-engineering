# Overlay procedures (VERIFIED-BINARY)

Specimen: `samples/source/OVL.PAS` — one
`overlay procedure p1` declared before `begin`.
Compiled with `P` (file output, not `C` — overlays
do not work with the RUN command, DOCUMENTED ch. 15.9).

Products: `OVL.COM` (7936 bytes) plus `OVL.000`
(128 bytes, the overlay file). Run-verified output:
`main`, `overlay`, `done` — the overlay is loaded
from disk on call.

## Overlay file format (observed)

The file is a sequence of records. Each record
starts with the 3-byte header `01 08 00`, followed
by code. The first record is the routine body:
`LD HL,<work-area>; CALL 0547h` (the same save
entry as a normal procedure), then the body, then
`CALL 017FDh; CALL 01E2Ah`. A second record holds
the exit: `LD DE,<work-area>; JP 0561h`. The exact
meaning of the header fields is not yet decoded.

Overlay calls from the main program reserve a shared
area sized to the largest overlay and load the file
on demand; multiple overlays in a row go into one
file (DOCUMENTED).

## Call-site pattern (VERIFIED-BINARY, `OVL.COM`)

Disassembling from the main entry (`1FAEh`, reached by
the stub's `JP` over the overlay table):

```
LD HL,00000h        ; overlay index (0 = first overlay)
LD DE,00001h        ; overlay file number (1 = *.000)
CALL 01F1Eh         ; trampoline just past the stub
```

At `01F1Eh` the stub area holds a 3-byte trampoline
`CALL 01C53h`, followed by the overlay directory:
`FF FF` + the 11-byte 8.3 name (`OVL     000`) + zero
padding to the main entry. `01C53h` (`overlay_load`)
saves HL/DE and the return address at `000F4h`/`000F6h`/
`000F0h`, then builds a BDOS file control block at
`FC5Ch` (11 bytes copied from the directory entry) to
open the overlay file. The overlay body is loaded at
the work area (`FC6Eh` in this specimen, the same base
the stub passes to `CALL 00515h`).

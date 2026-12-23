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
file (DOCUMENTED). The call-site pattern in the main
program was not disassembled.

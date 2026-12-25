# Runtime map

No byte-level runtime map exists yet. Populate the table only after
examining the original compiler and multiple generated programs.

DOCUMENTED layout for a PolyPascal-80 program file (manual SW1402
3.11, ch. 24.2, PDF pp. 164-166 — version differs from `org/PPAS.COM`
V3.10, so confirm against binaries before trusting any boundary):

| Address range | Contents | Evidence |
|---|---|---|
| `0000-00FF` | CP/M and run-time work area | DOCUMENTED |
| `0100-EOFR` | Run-time program part | DOCUMENTED |
| `EOFR-SOFP` | Unused; user machine-code routines may go here | DOCUMENTED |
| `SOFP-EOFP` | Object code (`<start>` = SOFP) | DOCUMENTED |

EOFR (end of runtime) is **not numeric in the manual**. Measured
2026-12-23 from V3.10 output (VERIFIED-BINARY): two generated
programs share 7,694 bytes (`0x0100-0x1E0D`) and both report
user code starting at `1F01`, so **EOFR = 0x1F01 for V3.10**.
Bytes `0x1E0E-0x1F00` (246 bytes) differ between outputs and are
per-program patched data (VERIFIED 2026-12-25: deterministic —
identical rebuilds match; decodes as patched code, e.g. `ARITH`
`ld de,0FC72h; call 00515h` at 0x1F0E, not uninitialized memory);
bytes `0x03-0x04` differ between
generated files and `PPAS.COM` itself. The manual also states
(PDF pp. 30-31) that `PROGRAM` writes a copy of the run-time
library first, so it always occupies the first part of a program
file.

| Start offset | End offset | CP/M address | Routine/data label | Evidence | Confidence |
|---:|---:|---:|---|---|---|

## Program-file layout, running from CP/M (ch. 24.2, p. 166)

DOCUMENTED for 3.11; EOFR/SOFP/PTOP are measured, not numeric:

| Address range | Contents | Evidence |
|---|---|---|
| `0100-EOFR` | Run-time program part | DOCUMENTED |
| `EOFR-SOFP` | Unused; user machine-code routines may go here | DOCUMENTED |
| `SOFP-EOFP` | Object code (`<start>` = SOFP) | DOCUMENTED |
| `EOFP-BOFH` | Unused | DOCUMENTED |
| `BOFH-` | Heap (grows up, via `hptr`) | DOCUMENTED |
| `-BOFR` | Procedure stack (via `rptr`) | DOCUMENTED |
| `-BOFS` | CPU stack (via `sptr`) | DOCUMENTED |
| `BOFS-FTOP` | Unused | DOCUMENTED |
| `FTOP-PTOP` | Program variables (`<slut>` = PTOP) | DOCUMENTED |
| `PTOP-LTOP` | Unused | DOCUMENTED |

Startup state (DOCUMENTED): `hptr = EOFP`, `sptr = FTOP`,
`rptr = BOFS - $400`. Invariant `hptr < rptr < sptr`. See
`analysis/manual-findings.md` for the full extraction.

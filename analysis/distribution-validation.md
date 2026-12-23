# Distribution validation (2026-12-23)

Question: can all codegen patterns from the demo programs in `org/` be
recognized against the catalogue? Answer: most, but not all. DATABASE
does not compile with the supplied V3.10 binary at all.

| Program | Build | Result |
|---|---|---|
| HEXDUMP | `ppas_mem` | recognized; new typed-file HYPOTHESIs recorded |
| QSORT | `ppas_mem` | recognized; `006CCh`/`00775h` HYPOTHESIs |
| CALC | `ppas_mem` (2,451 B at 8C5Ch) | 48 runtime targets; 19 unrecognized (real functions, string built-ins) |
| CROSSREF | `ppas_mem` (3,646 B at A4A8h) | 51 runtime targets; 15 unrecognized (`01D0Ah` HYPOTHESIS: `eof`) |
| INSTALL | `ppas` `P` (34,176 B; `C` gives Error 70 memory overflow) | 60 runtime targets below `1F01h`; 16 unrecognized (CRT family from INSTCRT) |
| INSTALL `C` without `PPAS.ERM` on disk | Error 70 still, but in `INSTCRT.PAS` line 279 instead of 163 — removing the error-message table frees memory, not enough here. Fall back to `P` (disk compile) when `C` overflows. |
| DATABASE | `ppas` and `ppas_mem` | **fails**: Error 4 (duplicate identifier) in `NPFKEY.PAS` line 16 (`VAR`), after `{$I DATMAN}`. Cause unproven; may be a V3.10 vs source-version mismatch. Do not assume. |

All unrecognized targets are listed in `analysis/runtime-routines.md`
as HYPOTHESIS with source context. The wrapper tools (`tools/ppas`,
`tools/ppas_mem`) now treat any `Error` in the log as failure, since on
a compile error PPAS drops into the editor (interactive by design).


## DATABASE Error 4 — diagnosed (VERIFIED-BINARY)

Root cause (confirmed by minimal reproducers, 2026-12-23): V3.10 accepts
only ONE `{$I}` include per compilation unit. A second `{$I}` fails with
`Error 4` ("Dubleret identifier") attributed to the second include file.
Reproducer: `TWOINC.PAS` with `{$I LIBONE}` + `{$I LIBTWO}` fails at
`LIBTWO.PAS line 1`; with only `{$I LIBONE}` it compiles. `DATABASE.PAS`
uses four includes (`DATMAN`, `NPFKEY`, `ADDKEY`, `DELKEY`), so it cannot
compile with this `PPAS.COM` V3.10. The `AT` declarations, `^Z` padding,
and `{$A+,I-,R-}` directives in the includes are innocent (all tested
in isolation and compile). PolyFile 1.10 was evidently built with a
compiler permitting multiple includes (version skew), or DATABASE.PAS
was never built with V3.10. Workaround for analysis: inline the include
texts (NK5 compiles) or concatenate the modules into one file.

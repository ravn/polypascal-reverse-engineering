# Controlled Pascal specimens

Place minimal `.PAS` files here. Change one language feature at a time and preserve exact source used for each generated `.COM`.

## Current specimens (2026-12-23)

- `PROGRAM.PAS` — working copy of the original `org/PRIMES.PAS` with
  the 82 trailing `^Z` (0x1A) EOF-padding bytes removed; otherwise
  byte-identical. Since 2026-12-24 (owner strip) it is identical to
  `org/PRIMES.PAS` itself; `samples/source/PRIMES.PAS` keeps the
  original padded 1,280-byte form.
  Compiles to `work/program.com` via `tools/ppas PROGRAM`.
- `MINIMAL.PAS` — 4-line `writeln('HELLO')` program; first
  generated-vs-generated prefix specimen (7,694-byte common prefix
  with `work/program.com`, EOFR = `0x1F01`).
- `PRIMES_expected_output.txt` — independent oracle for the PRIMES
  program: 3,246 width-8 fields, CR LF terminated, 25,970 bytes.

## Verified output semantics of PRIMES.PAS (VERIFIED-BINARY)

The compiled program prints `1` first (the source assumes 1 and 2
are prime), then every odd prime `3..29989` in ascending order,
each in an 8-character right-aligned field, on one line. The
largest printed value is 29,989 — the largest prime below 30,000;
no value reaches 30,000. Confirmed 2026-12-23 by two independent
algorithms: the trial-division oracle above (byte-for-byte match
via `tools/verify_primes.sh`) and a classic sieve of Eratosthenes
(set equality, ascending order, no duplicates).

Source files must use CRLF line endings: an LF-only file fails
with "Error 60" (syntax error, line 1) — verified 2026-12-23
with BYTECHAR.PAS. `^Z` EOF padding is not needed; emulators
add EOF themselves.

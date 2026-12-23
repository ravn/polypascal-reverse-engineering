#!/bin/sh
# End-to-end oracle: compile PRIMES.PAS with PPAS.COM under cpmemu and check
# the generated program's output byte-for-byte against the independent oracle.
# Requires the polypascal-cpmemu image (tools/cpmemu.Dockerfile).
set -eu
cd "$(dirname "$0")/.."
./tools/ppas PROGRAM
./tools/runcom work/program.com > work/program.out
if cmp -s work/program.out samples/source/PRIMES_expected_output.txt; then
    echo "verify_primes: ORACLE-MATCH"
else
    echo "verify_primes: ORACLE-DIFF" >&2
    exit 1
fi

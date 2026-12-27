#!/usr/bin/env bash
# Hard byte-identity gate for samples/source/RUNTIME.ASM (+ includes).
# Assembles with pasmo --alocal in Docker and compares against the first
# 7,694 bytes (0x1E0E) of work/program.com.
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -f work/program.com ]; then
    echo "ERROR: work/program.com not found (run tools/ppas PROGRAM first)" >&2
    exit 1
fi

rm -f work/runtime.bin

# Filter harmless unused-label warnings while preserving pasmo's exit code.
set +e
pasmo_out=$(docker run --rm -w /work/samples/source -v "$PWD":/work pasmo \
    pasmo --alocal /work/samples/source/RUNTIME.ASM /work/work/runtime.bin 2>&1)
pasmo_rc=$?
set -e

printf '%s\n' "$pasmo_out" | grep -v "^WARNING: Var .* is never used" || true
if [ "$pasmo_rc" -ne 0 ]; then
    echo "ERROR: pasmo assembly failed (exit $pasmo_rc)" >&2
    exit "$pasmo_rc"
fi

python3 -c '
import sys
actual = open("work/runtime.bin", "rb").read()
expected = open("work/program.com", "rb").read()[:0x1E0E]
if actual != expected:
    print(f"MISMATCH: actual={len(actual)} B, expected={len(expected)} B", file=sys.stderr)
    for i, (a, b) in enumerate(zip(actual, expected)):
        if a != b:
            print(f"  first diff at offset 0x{i:04X} (addr 0x{i+0x100:04X}): got 0x{a:02X}, expected 0x{b:02X}", file=sys.stderr)
            break
    sys.exit(1)
print(f"IDENTICAL ({len(actual)} bytes)")
'

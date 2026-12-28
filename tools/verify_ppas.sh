#!/usr/bin/env bash
# Hard byte-identity gate for disasm/PPAS.ASM (+ includes).
# Assembles with sjasmplus in Docker (SAVEBIN -> work/ppas_rebuilt.com)
# and compares against all 28,416 bytes (0100H..6FFFH) of org/PPAS.COM.
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -f org/PPAS.COM ]; then
    echo "ERROR: org/PPAS.COM not found" >&2
    exit 1
fi

rm -f work/ppas_rebuilt.com

docker run --rm -w /work/disasm -v "$PWD":/work sjasmplus \
    sjasmplus --nologo /work/disasm/PPAS.ASM

python3 -c '
import sys
actual = open("work/ppas_rebuilt.com", "rb").read()
expected = open("org/PPAS.COM", "rb").read()
if actual != expected:
    print(f"MISMATCH: actual={len(actual)} B, expected={len(expected)} B", file=sys.stderr)
    for i, (a, b) in enumerate(zip(actual, expected)):
        if a != b:
            print(f"  first diff at offset 0x{i:04X} (addr 0x{i+0x100:04X}): got 0x{a:02X}, expected 0x{b:02X}", file=sys.stderr)
            break
    sys.exit(1)
print(f"IDENTICAL ({len(actual)} bytes)")
'

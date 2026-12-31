#!/usr/bin/env bash
# Hard byte-identity gate for disasm/PPAS.ASM (+ includes).
# Uses native tools/mac/sjasmplus (or PATH sjasmplus) when available,
# falling back to Docker image sjasmplus:latest.
# SAVEBIN emits work/ppas_rebuilt.com, compared against org/PPAS.COM (28,416 B).
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -f org/PPAS.COM ]; then
    echo "ERROR: org/PPAS.COM not found" >&2
    exit 1
fi

run_asm() {
    rm -f work/ppas_rebuilt.com
    if [ -x ./tools/mac/sjasmplus ]; then
        (cd disasm && ../tools/mac/sjasmplus --nologo "$@" PPAS.ASM)
    elif command -v sjasmplus >/dev/null 2>&1; then
        (cd disasm && sjasmplus --nologo "$@" PPAS.ASM)
    else
        docker run --rm -w /work/disasm -v "$PWD":/work sjasmplus \
            sjasmplus --nologo "$@" /work/disasm/PPAS.ASM
    fi
}

check_identical() {
    local expected_path="$1"
    python3 -c '
import sys
actual = open("work/ppas_rebuilt.com", "rb").read()
expected = open(sys.argv[1], "rb").read()
if actual != expected:
    print(f"MISMATCH vs {sys.argv[1]}: actual={len(actual)} B, expected={len(expected)} B", file=sys.stderr)
    for i, (a, b) in enumerate(zip(actual, expected)):
        if a != b:
            print(f"  first diff at offset 0x{i:04X} (addr 0x{i+0x100:04X}): got 0x{a:02X}, expected 0x{b:02X}", file=sys.stderr)
            break
    sys.exit(1)
print(f"IDENTICAL ({len(actual)} bytes) -> {sys.argv[1]}")
' "$expected_path"
}

PICCOLO="archive_cache/ppas_variants/PPAS_30003066_e72cf7502.COM"
if [ -f "$PICCOLO" ]; then
    run_asm -DFIX_SCROLL_STATUS
    check_identical "$PICCOLO"
fi

if [ -f org/INSTALL.COM ]; then
    run_asm -DNO_MODINT_FIX
    python3 -c '
import sys
actual = open("work/ppas_rebuilt.com", "rb").read()
expected = open("org/INSTALL.COM", "rb").read()
lo, hi = 0x0240 - 0x0100, 0x1EFF - 0x0100
if actual[lo:hi] != expected[lo:hi]:
    print("MISMATCH vs org/INSTALL.COM RTL (0240..1EFF)", file=sys.stderr)
    sys.exit(1)
print(f"IDENTICAL RTL ({hi - lo} bytes, 0240..1EFF) -> org/INSTALL.COM (ppas310-fix1)")
'
fi

run_asm
check_identical org/PPAS.COM

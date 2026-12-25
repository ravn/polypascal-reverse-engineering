#!/bin/bash
# Build + demo the PolyPascal-80 Ghidra Function ID database (FIDB).
#
# Stage 1 (build):  import library sources (PPAS.COM + compiled
#                   samples) into project PPASFIDB, then build
#                   work/ghidra/PolyPascal80.fidb from them.
# Stage 2 (verify): fresh-import a target .COM with the FIDB
#                   registered as a *user* library pre-analysis, so
#                   vanilla Ghidra's "Function ID" analyzer recognizes
#                   the runtime on its own (no seeding scripts).
#
# Usage: tools/ghidra_fidb.sh [TARGET]      (default TARGET=HEXDUMP)
#        tools/ghidra_fidb.sh --apply [TARGET]
#          fast-iteration mode: reuse existing PPASFIDB project +
#          fidb, run ONLY the recognition (apply) stage.
# Outputs: work/ghidra/PolyPascal80.fidb, work/ghidra/fidb_build.json,
#          work/ghidra/<target>_fidb_report.json
set -euo pipefail
SKIP_BUILD=0
if [ "${1:-}" = "--apply" ]; then
    SKIP_BUILD=1
    shift
fi
TARGET="${1:-HEXDUMP}"
LOW=$(echo "$TARGET" | tr 'A-Z' 'a-z')
REPO=$(cd "$(dirname "$0")/.." && pwd)
GH="$REPO/work/ghidra/ghidra-12.2"
FIDB=/proj/work/ghidra/PolyPascal80.fidb

if [ ! -d "$GH/Extensions/Ghidra/Jython" ]; then
    unzip -qo "$GH"/Extensions/Ghidra/*_Jython.zip -d \
        "$GH/Extensions/Ghidra"
fi

# Library staging dir. STUB.COM is a 1-byte RET: it is imported last
# (alphabetically after D/H/P) and serves as the once-per-batch
# sentinel for the builder script, which runs while its own program is
# still checked out and must not re-open itself.
if [ $SKIP_BUILD -eq 0 ]; then
    rm -rf "$REPO/work/ghidra/fidb_src"
    mkdir -p "$REPO/work/ghidra/fidb_src"
    # Library sources are compiled PROGRAMS (not PPAS.COM itself: the
    # compiler binary is overlay-structured and would pollute the
    # library with non-runtime junk functions).
    cp "$REPO/samples/generated/HEXDUMP.COM" \
       "$REPO/samples/generated/DMDEC.COM" \
       "$REPO/work/ghidra/fidb_src/"
    rm -f "$REPO/work/ghidra/PolyPascal80.fidb" \
          "$REPO/work/ghidra/PolyPascal80.fidb.tmp"* \
          "$REPO/work/ghidra/fidb_build.json"
fi
rm -f "$REPO/work/ghidra/${LOW}_fidb_report.json"

docker run --rm -i --platform linux/amd64 \
    -v "$REPO":/proj -w /proj \
    -e HOME=/tmp -e SKIP_BUILD="$SKIP_BUILD" \
    eclipse-temurin:25-jdk bash /proj/tools/ghidra_fidb_inner.sh \
        "$FIDB" "$TARGET" "$LOW"

echo "--- build report ---"
cat "$REPO/work/ghidra/fidb_build.json"
echo
echo "--- $TARGET report ---"
head -c 1200 "$REPO/work/ghidra/${LOW}_fidb_report.json"
echo

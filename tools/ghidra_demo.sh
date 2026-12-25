#!/bin/bash
# Run Ghidra 12.2 headless analysis of a PPAS-compiled .COM with the
# PolyPascal-80 identification scripts, inside docker (JDK 21, amd64:
# the release ships only linux_x86_64 decompiler natives).
#
# Usage: tools/ghidra_demo.sh [NAME]      (default NAME=HEXDUMP)
# Requires: work/ghidra/ghidra-12.2 extracted (see repo docs), docker.
# Outputs:  work/ghidra/<name>_identify.json, <name>_decompiled.txt,
#           Ghidra project work/ghidra/projects/<name>.rep
set -euo pipefail
NAME="${1:-HEXDUMP}"
LOW=$(echo "$NAME" | tr 'A-Z' 'a-z')
REPO=$(cd "$(dirname "$0")/.." && pwd)
GH="$REPO/work/ghidra/ghidra-12.2"

# Jython ships as an extension zip; extract in place once (the zip's
# top-level directory is already named Jython/).
if [ ! -d "$GH/Extensions/Ghidra/Jython" ]; then
    unzip -qo "$GH"/Extensions/Ghidra/*_Jython.zip -d \
        "$GH/Extensions/Ghidra"
fi

rm -rf "$REPO/work/ghidra/projects/$NAME.rep" \
       "$REPO/work/ghidra/projects/$NAME.gpr" \
       "$REPO/work/ghidra/${LOW}_identify.json" \
       "$REPO/work/ghidra/${LOW}_decompiled.txt"
mkdir -p "$REPO/work/ghidra/projects"

docker run --rm --platform linux/amd64 \
    -v "$REPO":/proj -w /proj \
    -e HOME=/tmp eclipse-temurin:25-jdk bash -c "
    /proj/work/ghidra/ghidra-12.2/support/analyzeHeadless \
        /proj/work/ghidra/projects $NAME \
        -deleteProject \
        -import /proj/samples/generated/$NAME.COM \
        -loader BinaryLoader -loader-baseAddr 0x100 \
        -processor z80:LE:16:default \
        -scriptPath /proj/ghidra_scripts \
        -postScript ppas80_identify.py \
            /proj/analysis/runtime-routines.json \
            /proj/org/PPAS.COM \
            /proj/work/ghidra/${LOW}_identify.json \
        -postScript ppas80_export_decompile.py \
            /proj/work/ghidra/${LOW}_decompiled.txt
"

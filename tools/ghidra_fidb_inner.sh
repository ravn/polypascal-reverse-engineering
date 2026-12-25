#!/bin/bash
# Inner half of tools/ghidra_fidb.sh: runs INSIDE the temurin container
# (mounted at /proj). Invoked as: bash /proj/tools/ghidra_fidb_inner.sh
# <FIDB_PATH> <TARGET> <target_lower>
#
# Split out of the driver because docker `bash -c "<multiline>"` and
# `bash -s <<EOF` both silently executed only fragments of the inline
# payload (verified by in-container set -x traces 2026-12-26). A real
# file through the bind mount has zero quoting surface.
set -x
AH=/proj/work/ghidra/ghidra-12.2/support/analyzeHeadless
COMMON='-loader BinaryLoader -loader-baseAddr 0x100 -processor z80:LE:16:default -scriptPath /proj/ghidra_scripts'
FIDB=$1
TARGET=$2
LOW=$3

if [ "$SKIP_BUILD" != 1 ]; then
    rm -rf /proj/work/ghidra/projects/PPASFIDB.rep \
           /proj/work/ghidra/projects/PPASFIDB.gpr
    # Pass 1: import + identify (creates+names all functions; a raw
    # .COM has ZERO functions for FID otherwise). NO -deleteProject:
    # headless DELETES the project after the run when given, so the
    # next invocation could not find it (run2 lesson). Stale projects
    # are rm'd above instead.
    $AH /proj/work/ghidra/projects PPASFIDB \
        -import /proj/work/ghidra/fidb_src $COMMON \
        -postScript ppas80_identify.py \
            /proj/analysis/runtime-routines.json \
            /proj/org/PPAS.COM \
            /proj/work/ghidra/fidb_src_identify.json
    # Pass 2: -process over the SAVED project. Files are saved WITH
    # functions; ingest needs real DomainFiles (getFileID/save
    # location), which imported-unsaved files lack and postScripts
    # cannot create (DomainFileProxy.save -> ReadOnlyException).
    # -process takes AT MOST ONE bare filename (HeadlessOptions
    # .setRunScriptsNoImport throws otherwise), matched only within
    # the ROOT folder -- select that folder via the "NAME/folder"
    # project syntax: AnalyzeHeadless splits args[1] at the first
    # slash (DomainFolder.SEPARATOR; ':' is an invalid project char).
    # One invocation per source; the builder rebuilds the complete
    # library each run, so the last invocation publishes it.
    for SRC in DMDEC.COM HEXDUMP.COM; do
        $AH /proj/work/ghidra/projects PPASFIDB/fidb_src \
            -process $SRC -noanalysis $COMMON \
            -postScript ppas80_make_fidb.py $FIDB \
                /proj/work/ghidra/fidb_build.json
    done
fi

# Apply stage: THE vanilla-Ghidra demo. preScript does only the two
# things stock Ghidra cannot know (which fidb, where code starts);
# then the STOCK analyzers create functions and the stock "Function
# ID" analyzer matches them against our library. FidAnalyzer.added
# only relabels EXISTING functions (verified in source), so
# registration must precede analysis -> preScript.
# The project is KEPT (no -deleteProject; stale .rep/.gpr rm'd
# first, pass-1 lesson) so tools/ghidra_fidb.sh users can open it
# in the Ghidra GUI afterwards - see analysis/ghidra-fidb-guide.md.
rm -rf /proj/work/ghidra/projects/${TARGET}FID.rep \
       /proj/work/ghidra/projects/${TARGET}FID.gpr
$AH /proj/work/ghidra/projects ${TARGET}FID \
    -import /proj/samples/generated/$TARGET.COM $COMMON \
    -preScript ppas80_fidb_pre.py $FIDB 0x1F01 \
    -postScript ppas80_fidb_post.py \
        /proj/work/ghidra/${LOW}_fidb_report.json

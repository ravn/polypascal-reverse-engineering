#!/bin/bash
# Inside the ppasghidra container: launch the Ghidra GUI on the virtual
# display, opening a saved project AND one program in the CodeBrowser.
# GhidraRun.java (Features/Base) parses "<project.gpr>:<domainPath>" and
# calls launchDefaultTool(List.of(domainFile)) - no mouse clicks needed
# to get from cold start to a CodeBrowser on the analyzed program.
# Invoked: docker exec -d ppasghidra bash /proj/tools/ghidra_gui_run_inner.sh <GPR> <DOMAINPATH>
set -x
export DISPLAY=:99
GPR=$1
PROG=$2
mkdir -p "$HOME"
/proj/work/ghidra/ghidra-12.2/ghidraRun "${GPR}:${PROG}" > /tmp/ghidraRun.log 2>&1

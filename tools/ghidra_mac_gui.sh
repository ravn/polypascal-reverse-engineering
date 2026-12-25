#!/bin/bash
# Native macOS GUI automation for Ghidra screenshots. Replaces the
# Docker/Xvfb/XTest stack: XTest button events never reached the AWT
# windows (verified 2026-12-25, pristine no-WM session, 0 ButtonPress
# via xev -id; see analysis/ghidra-notes.md). Native CGEvent clicks
# and Vision OCR work; only screencapture needs a TCC grant.
#
# Preconditions:
#   - OpenJDK 21+ on PATH (this host: openjdk-25)
#   - work/ghidra-mac/ghidra_12.2_PUBLIC  (same zip the container uses)
#   - Terminal granted Screen Recording AND Accessibility
#     (System Settings -> Privacy & Security). Without Screen
#     Recording, screencapture fails with "could not create image
#     from display" and no GUI state is observable.
#   - Project files owned by the current user: container-created
#     projects fail with NotOwnerException (OWNER in .rep/project.prp
#     is "root"); fix with chown -R + sed VALUE="root" -> VALUE="ravn"
#     in every *.rep/project.prp.
#
# Usage:
#   tools/ghidra_mac_gui.sh build
#   tools/ghidra_mac_gui.sh launch [GPR] [DOMAIN]   (refuses if running)
#   tools/ghidra_mac_gui.sh shot <png>
#   tools/ghidra_mac_gui.sh click <x> <y> [count] [button]
#   tools/ghidra_mac_gui.sh stop
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=work/ghidra-mac/bin
DIST=work/ghidra-mac/ghidra_12.2_PUBLIC
LOG=~/Library/Ghidra/ghidra_12.2_PUBLIC/application.log

case "${1:-}" in
  build)
    mkdir -p "$BIN"
    clang -framework CoreGraphics -framework CoreFoundation \
      -o "$BIN/click" tools/mac/click.c
    clang -fobjc-arc -framework Vision -framework AppKit \
      -framework Foundation -o "$BIN/ocr" tools/mac/ocr.m
    echo "built $BIN/click and $BIN/ocr"
    ;;
  launch)
    if pgrep -f 'ghidra\.Ghidra' >/dev/null; then
      echo "Ghidra already running; refusing to open a second instance" >&2
      exit 1
    fi
    GPR=${2:-/Users/ravn/work/polypascal80-ghidra/work/ghidra/projects/HEXDUMPFID.gpr}
    DOM=${3:-/HEXDUMP.COM}
    GHIDRA_MAXMEM=4g nohup "$DIST/ghidraRun" "$GPR:$DOM" \
      > /tmp/ghidra-mac.log 2>&1 &
    echo "launched pid $!"
    for i in $(seq 1 18); do
      sleep 5
      if grep -q "Opening file from command line" "$LOG" 2>/dev/null; then
        echo "CodeBrowser opening on $DOM"
        exit 0
      fi
    done
    echo "Ghidra did not reach CodeBrowser within 90s; see $LOG" >&2
    exit 1
    ;;
  shot)
    screencapture -x "${2:?usage: shot <png>}"
    echo "--- OCR (pixel coords; divide by display scale for click points)"
    sips -g pixelWidth -g pixelHeight "$2" 2>/dev/null | grep pixel
    "$BIN/ocr" "$2" | head -30
    ;;
  click)
    exec "$BIN/click" "${@:2}"
    ;;
  stop)
    P=$(pgrep -f 'ghidra\.Ghidra' | head -1)
    [ -n "$P" ] && kill "$P" && echo "stopped $P" || echo "not running"
    ;;
  *)
    echo "usage: $0 {build|launch [GPR] [DOMAIN]|shot <png>|click <x> <y> [count] [button]|stop}" >&2
    exit 1
    ;;
esac

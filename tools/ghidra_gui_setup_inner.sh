#!/bin/bash
# Inside the ppasghidra GUI container: X11 stack for running the Ghidra
# GUI headfully under a virtual framebuffer (screenshots via import).
# Invoked: docker exec ppasghidra bash /proj/tools/ghidra_gui_setup_inner.sh
set -e
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
    xvfb x11-utils xdotool wmctrl imagemagick openbox \
    fontconfig fonts-dejavu-core libfreetype6
# Virtual display + minimal WM (Ghidra windows need a WM to activate/maximize).
Xvfb :99 -screen 0 1920x1200x24 > /tmp/xvfb.log 2>&1 &
sleep 2
DISPLAY=:99 openbox > /tmp/openbox.log 2>&1 &
sleep 2
xdotool getdisplaygeometry

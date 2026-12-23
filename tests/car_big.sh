#!/bin/sh
# car_big.sh <name> <spec>... : like car_sheet.sh but 1280x720 cells
cd "$(dirname "$0")/.."
timeout 590 xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --path . --resolution 1280x720 --rendering-method mobile res://tests/car_sheet.tscn -- "$@" 2>&1 | grep -i -A3 "SCRIPT ERROR\|saved" | head -30

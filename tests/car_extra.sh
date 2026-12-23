#!/bin/sh
# car_sheet.sh <name> <spec>...   -> shots/c3_<name>.png (each cell 800x450)
cd "$(dirname "$0")/.."
timeout ${T:-590} xvfb-run -a -s "-screen 0 800x450x24" godot --audio-driver Dummy --path . --resolution 800x450 --rendering-method mobile res://tests/car_extra.tscn -- "$@" 2>&1 | grep -v "^Godot\|^Vulkan\|^$" | grep -i -A3 "error\|saved\|warning" | head -30

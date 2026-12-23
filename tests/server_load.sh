#!/bin/bash
# Starts the exported server and measures memory and CPU with full rooms.
D=$(cd "$(dirname "$0")/.." && pwd); T=$(mktemp -d); cd "$T"
PORT=18081 "$D/builds/server/usr-server.x86_64" --headless -- --server > log 2>&1 &
P=$!; sleep 4; cat log | head -8; grep VmRSS /proc/$P/status
for n in 1 8 20; do
 c0=$(awk '{print $14+$15}' /proc/$P/stat)
 (cd "$D"; timeout 90 godot --headless res://tests/load_test.tscn -- $n 15 2>&1 | grep -E "clients")
 c1=$(awk '{print $14+$15}' /proc/$P/stat)
 echo "rooms=$n server_cpu=$((c1-c0)) centiseconds"; grep VmRSS /proc/$P/status
done
kill $P; tail -3 log

#!/bin/bash
# Internet room test against tools/fbtest-style server. usage: tests/relay.sh <server.js dir> [one-way delay ms]
D=$(cd "$(dirname "$0")/.." && pwd)
(cd $1; exec node srv.js $D/firebase/database.rules.json ${2:-0} > /tmp/fbsrv.log 2>&1) & S=$!
sleep 2; cd $D
timeout 170 godot --headless res://tests/relay_test.tscn -- --net-fb=http://127.0.0.1:5055 > /tmp/relay.log 2>&1
grep -viE "alsa|leaked|still in use|object.cpp|resource.cpp|^$" /tmp/relay.log | tail -40
pkill -P $S; kill $S 2>/dev/null; sort /tmp/fbsrv.log | uniq -c | sort -rn | head -14

#!/usr/bin/env bash
# usage: measure.sh <binary> ; prints: name size_bytes idle_rss_mb loaded_rss_mb
set -u
bin=$1; port=${PORT:-3999}
lsof -nP -iTCP:$port -sTCP:LISTEN >/dev/null && { echo "port $port busy" >&2; exit 1; }
PORT=$port "$bin" >/dev/null 2>&1 & pid=$!
for i in $(seq 1 100); do curl -sf localhost:$port/health >/dev/null && break; sleep 0.2; done
sleep 3
idle=$(ps -o rss= -p $pid)
oha -z 10s -c 50 --no-tui --output-format json http://localhost:$port/health >/tmp/oha.$$.json 2>/dev/null
loaded=$(ps -o rss= -p $pid)
rps=$(python3 -c "import json;print(round(json.load(open('/tmp/oha.$$.json'))['summary']['requestsPerSec']))")
kill $pid; wait $pid 2>/dev/null; rm -f /tmp/oha.$$.json
size=$(stat -f%z "$bin")
echo "$(basename $bin) $size $((idle/1024)) $((loaded/1024)) $rps $(sysctl -n vm.loadavg | awk '{print $2}')"

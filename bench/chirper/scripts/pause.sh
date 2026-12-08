#!/bin/sh
# Pauses MySQL for 3 seconds while an app serves 400 requests per second, then prints the failed
# requests and the app's thread count. A healthy app fails none and keeps a few threads.
#
#   scripts/pause.sh <app> [results-dir]
#
# ROC_MAX_THREADS, when set, reaches the app.
set -eu
cd "$(dirname "$0")/.."
app=$1
results=${2:-build/pause}

BENCHMARK_JS=$(pwd)/k6/pause.js APPS=$app PROFILES=pause scripts/run.sh "$results" &
runner=$!
until docker ps --format '{{.Names}}' | grep -qx chirper-k6; do
	kill -0 "$runner" 2>/dev/null || { echo "run.sh stopped before k6 started" >&2; exit 1; }
	sleep 1
done

sleep 30
docker pause chirper-mysql >/dev/null
sleep 3
docker unpause chirper-mysql >/dev/null
sleep 10
threads=$(docker exec chirper-app sh -c 'ls /proc/1/task | wc -l' | tr -d ' ')
wait "$runner"

out=$results/$app-pause
echo "$app: $(grep -E '^ *http_req_failed' "$out/summary.txt" | head -1 | sed 's/^ *//'), threads 10 s after the pause: $threads"

#!/bin/sh
# Runs workload B: a parity check of the response bodies, then two trials of each app.
# The second trial runs the apps in the reverse order.
# Usage: run.sh [RESULTS_DIR]
# Run scripts/build.sh first. Do not run a build or another load at the same time.
set -eu
BENCH=$(cd "$(dirname "$0")/.." && pwd)
RESULTS=${1:-$BENCH/results/$(date +%Y-%m-%d)-$(sysctl -n machdep.cpu.brand_string | tr 'A-Z ' 'a-z-')}
WORK=$BENCH/work
FIXTURE=$BENCH/fixture/out/bench.sqlite
DURATION=${DURATION:-20s}
WARMUP=${WARMUP:-5s}
CLIENTS=${CLIENTS:-10}
QUIET_CPU=${QUIET_CPU:-100}
PATHNAME=/api/bench/posts
APPS="basic-crud-rust basic-crud-rust-pin basic-crud-go lararoc-crud"
REVERSED="lararoc-crud basic-crud-go basic-crud-rust-pin basic-crud-rust"

# A fixed key for a throwaway database. It protects nothing.
APP_KEY=base64:YmVuY2htYXJrLWZpeHR1cmUta2V5LW5vdC1zZWNyZXQ=

[ -f "$FIXTURE" ] || { echo "No fixture. Run scripts/build.sh." >&2; exit 1; }
mkdir -p "$RESULTS/oha" "$RESULTS/samples" "$RESULTS/logs" "$RESULTS/parity"

port() {
	case $1 in
	basic-crud-rust) echo 8801 ;;
	basic-crud-go) echo 8802 ;;
	lararoc-crud) echo 8803 ;;
	basic-crud-rust-pin) echo 8804 ;;
	esac
}

# Waits until the summed %CPU of all processes is below QUIET_CPU, and saves the sum and the busiest programs.
# It saves no arguments, because the results go into the repository.
quiet() {
	tries=0
	while :; do
		busy=$(ps -A -o %cpu= | awk '{ s += $1 } END { print int(s) }')
		if [ "$busy" -lt "$QUIET_CPU" ]; then
			{
				echo "total ${busy}%"
				ps -A -o %cpu=,comm= | sort -nr | head -8 | awk '{ n = split($2, part, "/"); print $1, part[n] }'
			} > "$1"
			return
		fi
		tries=$((tries + 1))
		if [ "$tries" -gt 120 ]; then
			echo "The machine stayed busy (${busy}% CPU) for 10 minutes. Stopping." >&2
			exit 1
		fi
		echo "The machine is busy (${busy}% CPU). Waiting." >&2
		sleep 5
	done
}

# Starts APP on a fresh copy of the fixture and sets PID. Each app gets the same production settings.
start() {
	app=$1
	log=$2
	db=$WORK/$app/bench.sqlite
	rm -rf "${WORK:?}/$app"
	mkdir -p "$WORK/$app"
	cp "$FIXTURE" "$db"
	set -- PATH="$PATH" HOME="$HOME" APP_NAME="Basic CRUD" APP_ENV=production APP_DEBUG=false APP_KEY="$APP_KEY" \
		SESSION_DRIVER=database SESSION_LIFETIME=120 CACHE_STORE=memory QUEUE_CONNECTION=sync \
		LOG_CHANNEL=stderr LOG_LEVEL=info SERVER_HOST=127.0.0.1 SERVER_PORT="$(port "$app")" \
		APP_URL="http://127.0.0.1:$(port "$app")"
	case $app in
	basic-crud-rust | basic-crud-rust-pin)
		(cd "$BENCH/apps/vendor/$app" &&
			exec env -i "$@" DB_CONNECTION=sqlite DATABASE_URL="sqlite://$db?mode=rw" ./target/release/basic-crud-rust serve) > "$log" 2>&1 &
		;;
	basic-crud-go)
		# Laravel Go reads only DATABASE_URL, and stops if DB_CONNECTION names a connection it lacks.
		(cd "$BENCH/apps/vendor/basic-crud-go" &&
			exec env -i "$@" DATABASE_URL="sqlite:$db" ./bench-server serve) > "$log" 2>&1 &
		;;
	lararoc-crud)
		(cd "$BENCH/apps/lararoc-crud" &&
			exec env -i "$@" DB_CONNECTION=sqlite DATABASE_URL="sqlite://$db?mode=rw" ./app serve) > "$log" 2>&1 &
		;;
	esac
	PID=$!
	tries=0
	until curl -fsS -o /dev/null "http://127.0.0.1:$(port "$app")/up" 2>/dev/null; do
		tries=$((tries + 1))
		if [ "$tries" -gt 150 ] || ! kill -0 "$PID" 2>/dev/null; then
			echo "$app did not start. See $log." >&2
			stop
			exit 1
		fi
		sleep 0.2
	done
}

stop() {
	kill "$PID" 2>/dev/null || true
	wait "$PID" 2>/dev/null || true
}

now() {
	perl -MTime::HiRes=time -e 'printf "%.3f", time'
}

"$BENCH/scripts/env.sh" > "$RESULTS/env.txt"
echo "duration=$DURATION warmup=$WARMUP clients=$CLIENTS" > "$RESULTS/run.txt"

echo "Parity check"
: > "$RESULTS/parity/sha256.txt"
for app in $APPS; do
	start "$app" "$RESULTS/logs/parity-$app.log"
	url="http://127.0.0.1:$(port "$app")$PATHNAME"
	curl -fsS -D "$RESULTS/parity/$app.headers" -o "$RESULTS/parity/$app.json" "$url"
	stop
	size=$(wc -c < "$RESULTS/parity/$app.json" | tr -d ' ')
	sum=$(shasum -a 256 "$RESULTS/parity/$app.json" | cut -d' ' -f1)
	echo "$sum $size $app" >> "$RESULTS/parity/sha256.txt"
done
cat "$RESULTS/parity/sha256.txt"
if [ "$(cut -d' ' -f1 "$RESULTS/parity/sha256.txt" | sort -u | wc -l)" -ne 1 ]; then
	echo "The response bodies differ. No load test runs." >&2
	exit 1
fi

for trial in 1 2; do
	if [ "$trial" = 1 ]; then order=$APPS; else order=$REVERSED; fi
	for app in $order; do
		name=trial$trial-$app
		quiet "$RESULTS/logs/$name.quiet.txt"
		echo "Trial $trial: $app"
		start "$app" "$RESULTS/logs/$name.log"
		url="http://127.0.0.1:$(port "$app")$PATHNAME"
		"$BENCH/scripts/sample.sh" "$PID" "$RESULTS/samples/$name.txt" &
		sampler=$!
		# The samples of this second give the idle RSS.
		sleep 1
		{
			echo "started $(now)"
			oha -z "$WARMUP" -c "$CLIENTS" -w --no-tui --output-format quiet "$url"
			echo "measure_start $(now)"
			oha -z "$DURATION" -c "$CLIENTS" -w --no-tui --output-format json -o "$RESULTS/oha/$name.json" "$url"
			echo "measure_end $(now)"
		} > "$RESULTS/samples/$name.marks"
		stop
		wait "$sampler" 2>/dev/null || true
	done
done

python3 -I "$BENCH/scripts/summarize.py" "$RESULTS" > "$RESULTS/summary.md"
echo "Wrote $RESULTS/summary.md"

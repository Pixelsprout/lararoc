#!/bin/bash
# Serves example-app and the Rust example-app from the same directory, so both read the same
# views and assets, and compares their pages. The Roc host pins a newer Laravel version.
# With ROC_THREADS=1 the host reports the peak of Roc threads of each request in x-roc-threads.
set -u
cd "$(dirname "$0")/../../examples/example-app"
RUST=${RUST_EXAMPLE_APP:-/Users/braedenfoster/playground/roc-laravel-experiment/example-app/target/release/example-app}
ROC_PORT=${INERTIA_ROC_PORT:-8722}
RUST_PORT=${INERTIA_RUST_PORT:-8723}
if [ ! -x "$RUST" ]; then
	echo "no Rust example-app at $RUST"
	exit 1
fi
export APP_ENV=local APP_KEY="base64:$(head -c 32 /dev/urandom | base64)" APP_NAME=Laravel APP_URL=http://localhost \
	DB_CONNECTION=sqlite DATABASE_URL="sqlite://storage/app/database.sqlite?mode=rwc" SESSION_DRIVER=cookie
ROC_THREADS=1 roc main.roc serve --port "$ROC_PORT" >/dev/null 2>&1 &
roc_server=$!
"$RUST" serve --port "$RUST_PORT" >/dev/null 2>&1 &
rust_server=$!
trap 'pkill -P $roc_server 2>/dev/null; kill $roc_server $rust_server 2>/dev/null' EXIT
for _ in $(seq 1 120); do
	curl -s -o /dev/null "http://127.0.0.1:$ROC_PORT/" && curl -s -o /dev/null "http://127.0.0.1:$RUST_PORT/" && break
	sleep 0.5
done

fetch() {
	curl -s -i "http://127.0.0.1:$1$2" ${3:+-H "$3"} | tr -d '\r' | grep -v -i -E '^(date|x-request-id|set-cookie|x-roc-threads):'
}

failed=0
for target in / /nope; do
	for header in "" "X-Inertia: true"; do
		rust=$(fetch "$RUST_PORT" "$target" "$header" | sed 's/"laravelVersion":"0\.1\.5"/"laravelVersion":"0.1.6"/')
		roc=$(fetch "$ROC_PORT" "$target" "$header")
		if [ "$rust" = "$roc" ]; then
			echo "same: GET $target ${header:+with $header}"
		else
			echo "different: GET $target ${header:+with $header}"
			diff <(printf '%s\n' "$rust") <(printf '%s\n' "$roc")
			failed=1
		fi
	done
done

threads=$(curl -s -i "http://127.0.0.1:$ROC_PORT/" | tr -d '\r' | grep -i '^x-roc-threads:' | cut -d' ' -f2)
if [ "$threads" = 1 ]; then
	echo "one Roc thread for GET / at middleware depth 2"
else
	echo "GET / held ${threads:-no} Roc threads"
	failed=1
fi
exit "$failed"

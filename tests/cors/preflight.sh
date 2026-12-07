#!/bin/bash
# Serves example-app and compares its answer to a CORS preflight with the answer of the Rust
# example-app in expected.txt. The date and the request id change on each request.
set -u
cd "$(dirname "$0")"
HERE=$(pwd)
PORT=${CORS_PORT:-8712}
cd ../../examples/example-app
APP_ENV=local APP_KEY="base64:$(head -c 32 /dev/urandom | base64)" DB_CONNECTION=sqlite \
	DATABASE_URL="sqlite://storage/app/database.sqlite?mode=rwc" roc main.roc serve --port "$PORT" >/dev/null 2>&1 &
server=$!
trap 'pkill -P $server 2>/dev/null; kill $server 2>/dev/null' EXIT
for _ in $(seq 1 120); do
	curl -s -o /dev/null "http://127.0.0.1:$PORT/api/version" && break
	sleep 0.5
done
actual=$(curl -s -i -X OPTIONS "http://127.0.0.1:$PORT/api/version" \
	-H 'Origin: https://other.example' -H 'Access-Control-Request-Method: GET' \
	-H 'Access-Control-Request-Headers: x-custom' | tr -d '\r' | grep -v -i -E '^(date|x-request-id):|^$')
if [ "$actual" = "$(cat "$HERE/expected.txt")" ]; then
	echo "same headers"
else
	diff <(printf '%s\n' "$actual") "$HERE/expected.txt"
	exit 1
fi

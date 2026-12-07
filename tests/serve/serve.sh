# Sourced by the scripts in tests/serve. Starts `roc main.roc serve` in the current app directory
# with the given environment, and stops it at exit. The server output goes to $SERVE_LOG.
SERVE_LOG=$(mktemp)
serve() {
	local port=$1
	shift
	env APP_ENV=local APP_KEY="base64:$(head -c 32 /dev/urandom | base64)" DB_CONNECTION=sqlite \
		DATABASE_URL="sqlite://storage/app/database.sqlite?mode=rwc" "$@" roc main.roc serve --port "$port" >"$SERVE_LOG" 2>&1 &
	server=$!
	disown "$server"
	trap 'pkill -P $server 2>/dev/null; kill $server 2>/dev/null; rm -f "$SERVE_LOG"' EXIT
	for _ in $(seq 1 120); do
		curl -s -o /dev/null "http://127.0.0.1:$port/" && return 0
		sleep 0.5
	done
	echo "the server did not start"
	cat "$SERVE_LOG"
	return 1
}

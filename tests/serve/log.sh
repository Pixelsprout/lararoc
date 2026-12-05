#!/bin/bash
# Serves proofs with the JSON log format. One `Log.info!` call must write one JSON line with the
# message and the fields.
set -u
cd "$(dirname "$0")"
. ./serve.sh
PORT=${LOG_PORT:-8714}
cd ../../examples/proofs
serve "$PORT" LOG_FORMAT=json LOG_LEVEL=info || exit 1
curl -s -o /dev/null "http://127.0.0.1:$PORT/api/log"
sleep 0.5
lines=$(grep -F 'Proof log line' "$SERVE_LOG")
count=$(printf '%s\n' "$lines" | grep -c .)
if [ "$count" = 1 ] && printf '%s' "$lines" | jq -e \
	'select(.level == "info" and .target == "app" and .message == "Proof log line" and .request.path == "/api/log")
	| .fields.fields | fromjson | select(. == {id: 7, name: "proof"})' >/dev/null; then
	echo "ok: one JSON line with the message and the fields"
else
	echo "FAILED: the log line"; printf '%s\n' "$lines"; exit 1
fi

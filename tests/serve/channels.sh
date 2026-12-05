#!/bin/bash
# Serves example-app with a Reverb connection and asks /broadcasting/auth for two private channels.
set -u
cd "$(dirname "$0")"
. ./serve.sh
PORT=${CHANNELS_PORT:-8713}
cd ../../examples/example-app
serve "$PORT" SESSION_DRIVER=cookie BROADCAST_CONNECTION=reverb \
	REVERB_APP_ID=roc REVERB_APP_KEY=roc-key REVERB_APP_SECRET=roc-secret || exit 1

subscribe() {
	curl -s -X POST -H 'Sec-Fetch-Site: same-origin' --data-urlencode 'socket_id=1234.5678' \
		--data-urlencode "channel_name=private-$1" -w '\n%{http_code}' "http://127.0.0.1:$PORT/broadcasting/auth"
}
failed=0
answer=$(subscribe example-channel)
if [ "$(printf '%s' "$answer" | tail -1)" = 200 ] && printf '%s' "$answer" | head -1 | grep -q '^{"auth":"roc-key:'; then
	echo "ok: example-channel authorizes"
else
	echo "FAILED: example-channel"; printf '%s\n' "$answer" | tail -3; failed=1
fi
code=$(subscribe unknown-channel | tail -1)
if [ "$code" = 403 ]; then echo "ok: an unknown channel is 403"; else echo "FAILED: unknown channel gave $code"; failed=1; fi
exit "$failed"

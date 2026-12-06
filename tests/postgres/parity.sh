#!/bin/bash
# Runs example-app and the Rust example-app on Postgres with the .env of the Rust example-app,
# and compares migrate:fresh --seed, the schema, the pages, the health check, inspire, and the
# feature tests. Each app gets its own database on the same server.
#
# POSTGRES_CONTAINER names a running Postgres container that trusts the user postgres.
# POSTGRES_PORT is its port on 127.0.0.1. RUST_PG_EXAMPLE_APP is a Rust example-app binary built
# with the feature database-postgres.
set -u
cd "$(dirname "$0")/../../examples/example-app"
CONTAINER=${POSTGRES_CONTAINER:?set POSTGRES_CONTAINER}
PG_PORT=${POSTGRES_PORT:?set POSTGRES_PORT}
RUST=${RUST_PG_EXAMPLE_APP:?set RUST_PG_EXAMPLE_APP}
RUST_ENV=${RUST_EXAMPLE_APP_ENV:-/Users/braedenfoster/playground/roc-laravel-experiment/example-app/.env}
ROC_PORT=${POSTGRES_ROC_PORT:-8732}
RUST_PORT=${POSTGRES_RUST_PORT:-8733}
BASE="postgres://postgres@127.0.0.1:$PG_PORT"

set -a
# shellcheck disable=SC1090
. "$RUST_ENV"
set +a
export DB_CONNECTION=postgres

failed=0
same() {
	if [ "$2" = "$3" ]; then
		echo "same: $1"
	else
		echo "different: $1"
		diff <(printf '%s\n' "$2") <(printf '%s\n' "$3")
		failed=1
	fi
}
psql() { docker exec "$CONTAINER" psql -U postgres -At "$@"; }
rust() { DATABASE_URL="$BASE/laravel_rust" "$RUST" "$@"; }
roc_app() { DATABASE_URL="$BASE/laravel_roc" roc main.roc "$@"; }

psql -c 'DROP DATABASE IF EXISTS laravel_rust' -c 'DROP DATABASE IF EXISTS laravel_roc' >/dev/null 2>&1

# The time of each step and the database name differ.
strip_times() { sed -E -e 's/[0-9.]+(ms|s)$/TIME/' -e 's/laravel_r(ust|oc)/DATABASE/g'; }
same "migrate:fresh --seed" "$(rust migrate:fresh --seed 2>&1 | strip_times)" "$(roc_app migrate:fresh --seed 2>&1 | strip_times)"

schema() { docker exec "$CONTAINER" pg_dump -U postgres -s --no-owner "$1" | grep -v -E '^(--|\\(un)?restrict )'; }
same "the schema" "$(schema laravel_rust)" "$(schema laravel_roc)"

seeded="select count(*), min(name), min(email), min(substr(password, 1, 4)), count(email_verified_at), count(created_at), count(updated_at) from users"
same "the seeded user" "$(psql -d laravel_rust -c "$seeded")" "$(psql -d laravel_roc -c "$seeded")"
same "the migrations table" "$(psql -d laravel_rust -c 'select migration, batch from migrations order by id')" \
	"$(psql -d laravel_roc -c 'select migration, batch from migrations order by id')"

quote_line='^[^ ].* - [A-Z]'
for app in rust roc_app; do
	if output=$($app inspire 2>&1) && printf '%s\n' "$output" | grep -q "$quote_line"; then echo "ok: $app inspire prints a quote"; else echo "FAILED: $app inspire"; printf '%s\n' "$output"; failed=1; fi
done

DATABASE_URL="$BASE/laravel_roc" roc main.roc serve --port "$ROC_PORT" >/dev/null 2>&1 &
roc_server=$!
DATABASE_URL="$BASE/laravel_rust" "$RUST" serve --port "$RUST_PORT" >/dev/null 2>&1 &
rust_server=$!
trap 'pkill -P $roc_server 2>/dev/null; kill $roc_server $rust_server 2>/dev/null' EXIT
for _ in $(seq 1 120); do
	curl -s -o /dev/null "http://127.0.0.1:$ROC_PORT/up" && curl -s -o /dev/null "http://127.0.0.1:$RUST_PORT/up" && break
	sleep 0.5
done

# A cookie value is random. The names and attributes of each cookie must match.
fetch() {
	curl -s -i "http://127.0.0.1:$1$2" ${3:+-H "$3"} | tr -d '\r' | grep -v -i -E '^(date|x-request-id):' \
		| sed -E -e 's/^(set-cookie: [^=]+=)[^;]*/\1VALUE/' -e 's/"laravelVersion":"0\.1\.[0-9]"/"laravelVersion":"VERSION"/' \
			-e 's/"laravel":"0\.1\.[0-9]"/"laravel":"VERSION"/' -e 's/"version":"[0-9a-f]*"/"version":"ASSETS"/'
}
for target in / /nope /api/version /api/nope /up; do
	for header in "" "X-Inertia: true"; do
		[ -n "$header" ] && [ "${target#/api}" != "$target" ] && continue
		same "GET $target ${header:+with $header}" "$(fetch "$RUST_PORT" "$target" "$header")" "$(fetch "$ROC_PORT" "$target" "$header")"
	done
done
same "the database sessions" "$(psql -d laravel_rust -c 'select count(*) > 0 from sessions')" "$(psql -d laravel_roc -c 'select count(*) > 0 from sessions')"

# The feature tests read .env.testing, so they run without the .env of the Rust example-app.
echo "the feature tests on Postgres:"
if env -i PATH="$PATH" HOME="$HOME" APP_ENV=testing DB_CONNECTION=postgres DATABASE_URL="$BASE/laravel_roc" roc main.roc test; then echo "ok: feature tests"; else failed=1; fi
exit "$failed"

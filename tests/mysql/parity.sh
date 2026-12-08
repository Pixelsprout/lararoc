#!/bin/bash
# Runs example-app and the Rust example-app on MySQL with the .env of the Rust example-app,
# and compares migrate:fresh --seed, the schema, the pages, the health check, inspire, and the
# feature tests. Each app gets its own database on the same server.
#
# MYSQL_CONTAINER names a running MySQL container whose user root has no password.
# MYSQL_PORT is its port on 127.0.0.1. RUST_MYSQL_EXAMPLE_APP is a Rust example-app binary built
# with the feature database-mysql. RUST_EXAMPLE_APP_ENV is the .env of that app.
set -u
cd "$(dirname "$0")/../../examples/example-app"
CONTAINER=${MYSQL_CONTAINER:?set MYSQL_CONTAINER}
MY_PORT=${MYSQL_PORT:?set MYSQL_PORT}
RUST=${RUST_MYSQL_EXAMPLE_APP:?set RUST_MYSQL_EXAMPLE_APP}
RUST_ENV=${RUST_EXAMPLE_APP_ENV:?set RUST_EXAMPLE_APP_ENV}
ROC_PORT=${MYSQL_ROC_PORT:-8742}
RUST_PORT=${MYSQL_RUST_PORT:-8743}
BASE="mysql://root@127.0.0.1:$MY_PORT"

set -a
# shellcheck disable=SC1090
. "$RUST_ENV"
set +a
export DB_CONNECTION=mysql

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
mysql() { docker exec "$CONTAINER" mysql -u root -N -B "$@"; }
rust() { DATABASE_URL="$BASE/laravel_rust" "$RUST" "$@"; }
roc_app() { DATABASE_URL="$BASE/lararoc" roc main.roc "$@"; }

mysql -e 'DROP DATABASE IF EXISTS laravel_rust; DROP DATABASE IF EXISTS lararoc; DROP DATABASE IF EXISTS lararoc_notes' >/dev/null 2>&1

# The time of each step and the database name differ.
strip_times() { sed -E -e 's/[0-9.]+(ms|s)$/TIME/' -e 's/laravel_rust|lararoc/DATABASE/g'; }
same "migrate:fresh --seed" "$(rust migrate:fresh --seed 2>&1 | strip_times)" "$(roc_app migrate:fresh --seed 2>&1 | strip_times)"

# The next AUTO_INCREMENT value depends on the seeded rows, not on the schema.
schema() { docker exec "$CONTAINER" mysqldump -u root --no-data --skip-comments --skip-dump-date "$1" | sed -E 's/ AUTO_INCREMENT=[0-9]+//'; }
same "the schema" "$(schema laravel_rust)" "$(schema lararoc)"

seeded="select count(*), min(name), min(email), min(substr(password, 1, 4)), count(email_verified_at), count(created_at), count(updated_at) from users"
same "the seeded user" "$(mysql laravel_rust -e "$seeded")" "$(mysql lararoc -e "$seeded")"
same "the migrations table" "$(mysql laravel_rust -e 'select migration, batch from migrations order by id')" \
	"$(mysql lararoc -e 'select migration, batch from migrations order by id')"

quote_line='^[^ ].* - [A-Z]'
for app in rust roc_app; do
	if output=$($app inspire 2>&1) && printf '%s\n' "$output" | grep -q "$quote_line"; then echo "ok: $app inspire prints a quote"; else echo "FAILED: $app inspire"; printf '%s\n' "$output"; failed=1; fi
done

DATABASE_URL="$BASE/lararoc" roc main.roc serve --port "$ROC_PORT" >/dev/null 2>&1 &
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
same "the database sessions" "$(mysql laravel_rust -e 'select count(*) > 0 from sessions')" "$(mysql lararoc -e 'select count(*) > 0 from sessions')"

# The feature tests read .env.testing, so they run without the .env of the Rust example-app.
echo "the feature tests on MySQL:"
if env -i PATH="$PATH" HOME="$HOME" APP_ENV=testing DB_CONNECTION=mysql DATABASE_URL="$BASE/lararoc" roc main.roc test; then echo "ok: feature tests"; else failed=1; fi

# The notes app covers models, relations, pagination, and authentication.
echo "the notes app feature tests on MySQL:"
if (cd ../notes-app && env -i PATH="$PATH" HOME="$HOME" APP_ENV=testing DB_CONNECTION=mysql DATABASE_URL="$BASE/lararoc_notes" roc main.roc test); then echo "ok: notes app feature tests"; else failed=1; fi
exit "$failed"

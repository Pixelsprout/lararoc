#!/bin/bash
# Runs every test suite of the platform, the docs site and the example apps. Run ./build.sh first.
set -u
cd "$(dirname "$0")"
ROOT=$(pwd)
failed=0

step() { printf '\n== %s\n' "$*"; }
fail() { echo "FAILED: $*"; failed=1; }
# expect <label> <grep option: -E, -F, or -G> <text> <pattern>. A failure prints the text.
expect() {
	if printf '%s\n' "$3" | grep -q "$2" -- "$4"; then echo "ok: $1"; else fail "$1"; printf '%s\n' "$3"; fi
}

step "starter kits"
installer/test.sh || fail "starter kit selection"
(installer/generate.sh && roc check installer/main.roc && roc test installer/main.roc) || fail "installer"

installer/test-signals.sh || fail "Signals starter without Git or Zig"

step "host tests"
(set -o pipefail; cd "$ROOT/host" && cargo test --release --lib --locked 2>&1 | grep -E '^test |panicked|^error') || fail "host tests"

step "docs site: page tests"
roc test "$ROOT/site/Page.roc" || fail "docs site page tests"

step "docs site: Roc highlighting tests"
npm test --prefix "$ROOT/site" --silent || fail "docs site Roc highlighting tests"

for app in examples/*/; do
	cd "$ROOT/$app"
	step "$app: roc check"
	roc check main.roc || fail "$app roc check"
	step "$app: pure tests"
	roc test main.roc || fail "$app roc test"
	step "$app: feature tests"
	APP_ENV=testing roc main.roc test || fail "$app feature tests"
done

cd "$ROOT/examples/example-app"
step "the test gate refuses APP_ENV=local"
if APP_ENV=local roc main.roc test >/dev/null 2>&1; then fail "the test gate"; else echo "refused"; fi

step "the database section adds the postgres connection"
# An undefined connection gives "isn't defined". The defined one connects, or names its server.
output=$(APP_ENV=local APP_KEY="base64:$(head -c 32 /dev/urandom | base64)" DB_CONNECTION=sqlite \
	DATABASE_URL="sqlite://storage/app/database.sqlite?mode=rwc" roc main.roc migrate:status --database=postgres 2>&1)
if ! printf '%s\n' "$output" | grep -q "isn't defined" && printf '%s\n' "$output" | grep -q -i -e postgres -e migration; then
	echo "defined"
else
	fail "the postgres connection"; printf '%s\n' "$output"
fi

step "a CORS preflight to /api/version"
"$ROOT/tests/cors/preflight.sh" || fail "the CORS preflight"

step "the session guard: example-app starts with it"
if APP_ENV=local APP_KEY="base64:$(head -c 32 /dev/urandom | base64)" roc main.roc route:list >/dev/null 2>&1; then
	echo "started"
else
	fail "example-app with the guard"
fi

step "the session guard: a model without remember_token stops at start"
cd "$ROOT/examples/proofs"
if output=$(APP_ENV=local roc BadGuard.roc route:list 2>&1); then
	fail "BadGuard started"
elif printf '%s\n' "$output" | grep -qF 'on the model of table `users`; it has no remember_token'; then
	echo "stopped"
else
	fail "BadGuard message"
	printf '%s\n' "$output"
fi

# App commands: the command pool, the console effects, the schedule, and the start check.
COMMAND_DIR=$(mktemp -d)
command() {
	APP_ENV=local APP_KEY="base64:$(head -c 32 /dev/urandom | base64)" DB_CONNECTION=sqlite \
		DATABASE_URL="sqlite://$COMMAND_DIR/database.sqlite?mode=rwc" roc "$@"
}
cd "$ROOT/examples/example-app"
step "commands: inspire, list, help, schedule:list"
if output=$(command main.roc inspire 2>&1) && printf '%s\n' "$output" | grep -q '^[^ ].* - [A-Z]'; then
	echo "ok: inspire prints a quote"
else
	fail "inspire"; printf '%s\n' "$output"
fi
expect "list shows inspire" -E "$(command main.roc list 2>&1)" '^  inspire +Display an inspiring quote$'
expect "help inspire" -E "$(command main.roc help inspire 2>&1)" '^Display an inspiring quote$'
expect "schedule:list shows inspire hourly" -E "$(command main.roc schedule:list 2>&1)" '^inspire +0 \* \* \* \* '
cd "$ROOT/examples/proofs"
step "commands: an Err exits with 1 and prints one line"
output=$(command main.roc proofs:abort 2>&1); code=$?
if [ "$code" = 1 ] && [ "$output" = "the command stopped with Abort(1)" ]; then echo "ok: Abort(1)"; else fail "Abort(1) exit $code"; printf '%s\n' "$output"; fi
output=$(command main.roc proofs:framework-failure 2>&1); code=$?
if [ "$code" = 1 ] && [ "$(printf '%s\n' "$output" | wc -l | tr -d ' ')" = 1 ] && printf '%s\n' "$output" | grep -q '^no such table: missing_rows'; then
	echo "ok: the framework failure"
else
	fail "the framework failure exit $code"; printf '%s\n' "$output"
fi
step "commands: Console styles and schedule:run"
expect "Console.line!" -E "$(command main.roc proofs:write 2>/dev/null)" '^a line$'
expect "Console.error!" -E "$(command main.roc proofs:write 2>&1 >/dev/null)" 'an error'
expect "schedule:run starts proofs:write" -E "$(command main.roc schedule:run 2>&1)" 'proofs:write'
step "commands: a framework command name stops the app at start"
output=$(command BadCommand.roc inspire 2>&1); code=$?
expected='The Application has 2 problems.
- the command "serve" has the name of a framework command
- the command "list" has the name of a framework command'
if [ "$code" = 1 ] && [ "$output" = "$expected" ]; then echo "stopped"; else fail "BadCommand exit $code"; printf '%s\n' "$output"; fi
rm -rf "$COMMAND_DIR"
cd "$ROOT/examples/proofs"

step "the command test fails an assertion on an unknown response"
output=$(APP_ENV=testing roc BadAssertion.roc test 2>&1); code=$?
if [ "$code" = 1 ] && printf '%s\n' "$output" | grep -qF 'FAIL  an assertion on an unknown response' \
	&& printf '%s\n' "$output" | grep -qF 'the assertion names the response 999, which this test did not get'; then
	echo "failed the test"
else
	fail "BadAssertion exit $code"; printf '%s\n' "$output"
fi

step "the command test fails a request that the host refuses"
output=$(APP_ENV=testing roc BadRequests.roc test 2>&1); code=$?
if [ "$code" = 1 ] && printf '%s\n' "$output" | grep -qF 'Tests: 2 failed, 0 passed' \
	&& printf '%s\n' "$output" | grep -qF 'POST /echo: acting_as found no user with the id 4242' \
	&& printf '%s\n' "$output" | grep -qF 'POST /echo: the form field `tags` has a nested value'; then
	echo "failed both tests"
else
	fail "BadRequests exit $code"; printf '%s\n' "$output"
fi

step "the command test records each failed page check"
output=$(APP_ENV=testing roc BadPageChecks.roc test 2>&1); code=$?
missing=""
for message in 'Tests: 2 failed, 0 passed' \
	'expected Inertia prop `items` to have 3 items, but it has 2' \
	'unexpected value of Inertia prop `note.title`' \
	'unexpected Inertia flash data `note.title`' \
	'expected status 201 Created, got 200 OK' \
	'expected the Inertia page to have prop `toast`'; do
	printf '%s\n' "$output" | grep -qF "$message" || missing="$missing
  $message"
done
if [ "$code" = 1 ] && [ -z "$missing" ]; then
	echo "recorded each failure"
else
	fail "BadPageChecks exit $code, missing:$missing"; printf '%s\n' "$output"
fi

step "a failed database assertion records a failure and the test goes on"
output=$(APP_ENV=testing roc BadDatabaseAssertion.roc test 2>&1); code=$?
if [ "$code" = 1 ]; then echo "ok: exits 1"; else fail "BadDatabaseAssertion exit $code"; fi
expect "four failed tests" -F "$output" 'Tests: 4 failed, 0 passed, 4 total'
expect "has with another email" -F "$output" 'expected the `users` table to have a row matching {"email":"other@example.com"}, but its only row is:'
expect "missing with a present row" -F "$output" 'expected the `users` table to have no row matching {"email":'
expect "the first failed count" -F "$output" 'expected the `users` table to have 5 rows, but it has 0 rows'
expect "the count after the failure" -F "$output" 'expected the `users` table to have 6 rows, but it has 1 row'
expect "the query count" -F "$output" 'expected 1 database query, but 2 ran'
if printf '%s\n' "$output" | grep -q 'src/testing.rs'; then fail "a failure names a host line"; printf '%s\n' "$output"; else echo "ok: no host line"; fi

step "a failed response assertion records a failure and the chain goes on"
output=$(APP_ENV=testing roc BadResponseAssertion.roc test 2>&1); code=$?
if [ "$code" = 1 ]; then echo "ok: exits 1"; else fail "BadResponseAssertion exit $code"; fi
expect "four failed tests" -F "$output" 'Tests: 4 failed, 0 passed, 4 total'
expect "assert_invalid! on body" -F "$output" '- expected validation errors for `body`'
expect "assert_session_has_input! after the failure" -F "$output" '- expected the old input `body` to be "Bread", but it'"'"'s "Milk"'
expect "assert_session_missing_input! on a flashed field" -F "$output" '- expected no old input `body`, but it'"'"'s "Milk"'
expect "assert_invalid! on a valid post" -F "$output" '- expected validation errors'
expect "assert_authenticated! for a guest" -F "$output" '- expected a user to be logged in, but the session has none'
expect "assert_guest! after a login" -F "$output" '- expected no user to be logged in, but the user with ID 1 is'
expect "the assertion after assert_guest!" -F "$output" '- expected a redirect to http://localhost/nowhere'
if [ "$(printf '%s\n' "$output" | grep -c -- '- expected a user to be logged in')" = 2 ]; then
	echo "ok: acting_as fails assert_authenticated!"
else
	fail "acting_as and assert_authenticated!"; printf '%s\n' "$output"
fi

step "notes-app feature tests do not read local Vite output"
cd "$ROOT/examples/notes-app"
if [ -e public/build ]; then
	echo "skipped: public/build exists, and the feature tests above ran with it"
else
	mkdir -p public/build
	echo '{"resources/js/app.tsx":{"file":"assets/app-test.js","isEntry":true,"src":"resources/js/app.tsx"}}' >public/build/manifest.json
	APP_ENV=testing roc main.roc test >/dev/null || fail "notes-app feature tests with a Vite manifest"
	rm -rf public/build
fi
cd "$ROOT/examples/proofs"

step "route middleware in an app with no login or home route"
APP_ENV=testing roc NoAuthPages.roc test || fail "NoAuthPages feature tests"

step "a seeded test draws the same fake values in two runs"
fake_values() { APP_ENV=testing TRACE=1 roc Fakes.roc test 2>&1 >/dev/null | sed 's/^\[thread [^]]*\] //'; }
first=$(fake_values)
if ! printf '%s\n' "$first" | grep -q '^Fake [a-z].*\.$'; then
	fail "no sentence in the Fake trace"; printf '%s\n' "$first"
elif [ "$first" = "$(fake_values)" ]; then
	echo "same values"
else
	fail "the Fake values changed between runs"
fi

step "a private channel with a Reverb connection"
"$ROOT/tests/serve/channels.sh" || fail "the channels"

step "Log.info! writes one JSON line"
"$ROOT/tests/serve/log.sh" || fail "the log line"

step "Inertia pages equal the Rust example-app, one Roc thread per request"
if [ -n "${RUST_EXAMPLE_APP:-}" ]; then
	"$ROOT/tests/inertia/parity.sh" || fail "the Inertia pages"
else
	echo "skipped: set RUST_EXAMPLE_APP"
fi

step "example-app on Postgres equals the Rust example-app"
if [ -n "${POSTGRES_CONTAINER:-}" ]; then
	"$ROOT/tests/postgres/parity.sh" || fail "the Postgres parity"
else
	echo "skipped: set POSTGRES_CONTAINER, POSTGRES_PORT, RUST_PG_EXAMPLE_APP, and RUST_EXAMPLE_APP_ENV"
fi

step "example-app on MySQL equals the Rust example-app"
if [ -n "${MYSQL_CONTAINER:-}" ]; then
	"$ROOT/tests/mysql/parity.sh" || fail "the MySQL parity"
else
	echo "skipped: set MYSQL_CONTAINER, MYSQL_PORT, RUST_MYSQL_EXAMPLE_APP, and RUST_EXAMPLE_APP_ENV"
fi

step "migrations: each file name is M and the migration name"
for file in "$ROOT"/examples/*/database/migrations/M[0-9]*.roc; do
	name=$(basename "$file" .roc)
	if grep -qF "Migration.new(\"${name#M}\"" "$file"; then echo "ok: $name"; else fail "the migration name in $file"; fi
done

# The schema fixture records the tables and indexes that the example app creates on SQLite.
cd "$ROOT/examples/example-app"
MIGRATE_DIR=$(mktemp -d)
migrate() {
	APP_ENV=local DB_CONNECTION=sqlite DATABASE_URL="sqlite://$MIGRATE_DIR/database.sqlite?mode=rwc" roc main.roc "$@" 2>&1
}
step "migrations: migrate:status, migrate, migrate:fresh"
expect "status lists 3 pending" -G "$(migrate migrate:status)" "0001_01_01_000002_create_jobs_table *pending"
expect "migrate runs 3" -G "$(migrate migrate)" "3 migrations ran"
expect "batch 1" -G "$(migrate migrate:status)" "0001_01_01_000000_create_users_table *1 *ran"
expect "second migrate runs none" -G "$(migrate migrate)" "No pending migrations"
if [ "$(sqlite3 "$MIGRATE_DIR/database.sqlite" .schema)" = "$(cat "$ROOT/tests/migrate/expected-schema.sql")" ]; then echo "ok: schema"; else fail "schema"; fi
sqlite3 "$MIGRATE_DIR/database.sqlite" "insert into cache (key, value, expiration) values ('k', 'v', 0)"
expect "migrate:fresh runs 3" -G "$(migrate migrate:fresh)" "3 migrations ran"
if [ "$(sqlite3 "$MIGRATE_DIR/database.sqlite" "select count(*) from cache")" = 0 ]; then echo "ok: fresh tables"; else fail "fresh tables"; fi
step "migrations: a command that a Roc app cannot use"
if migrate schema:dump --prune --path "$MIGRATE_DIR/schema.sql" >/dev/null; then fail "schema:dump --prune exit code"; else echo "ok: schema:dump --prune exits 1"; fi
expect "schema:dump works" -G "$(migrate schema:dump --path "$MIGRATE_DIR/schema.sql")" "dumped"
rm -rf "$MIGRATE_DIR"

# A copy of the example-app next to it, so `../../platform/main.roc` still resolves. The dot keeps
# it out of `examples/*/`.
step "migrations: make:migration writes and registers a migration that runs"
MAKE_DIR=$(mktemp -d "$ROOT/examples/.make-migration.XXXXXX")
cp -R "$ROOT/examples/example-app/." "$MAKE_DIR"
cd "$MAKE_DIR"
make_migration() {
	APP_ENV=local DB_CONNECTION=sqlite DATABASE_URL="sqlite://$MAKE_DIR/database.sqlite?mode=rwc" roc main.roc "$@" 2>&1
}
expect "create_posts_table" -G "$(make_migration make:migration create_posts_table)" "Migration created at .database/migrations/M[0-9_]*_create_posts_table.roc"
# The framework runs migrations in name order, so the second one needs a later timestamp.
sleep 1
expect "add_slug_to_posts_table" -G "$(make_migration make:migration add_slug_to_posts_table)" "Migration created at .database/migrations/M[0-9_]*_add_slug_to_posts_table.roc"
expect "registered" -G "$(grep -c '_posts_table.migration,' database/migrations/Migrations.roc)" "^2$"
roc check main.roc >/dev/null 2>&1 || fail "roc check after make:migration"
expect "the new migrations run" -G "$(make_migration migrate)" "5 migrations ran"
expect "posts table" -G "$(sqlite3 "$MAKE_DIR/database.sqlite" .schema)" 'CREATE TABLE .posts. (.id. integer primary key'
cd "$ROOT"
rm -rf "$MAKE_DIR"

cd "$ROOT/examples/example-app"
SEED_DIR=$(mktemp -d)
seed() {
	APP_ENV=local DB_CONNECTION=sqlite DATABASE_URL="sqlite://$SEED_DIR/database.sqlite?mode=rwc" roc main.roc "$@" 2>&1
}
seeded_user() {
	sqlite3 "$SEED_DIR/database.sqlite" "select count(*), min(name), min(email), min(substr(password, 1, 4)), count(created_at), count(updated_at) from users"
}
expect_user() {
	if [ "$(seeded_user)" = "1|Test User|test@example.com|\$2y\$|1|1" ]; then echo "ok: $1"; else fail "$1"; seeded_user; fi
}
step "seeder: db:seed, migrate --seed, migrate:fresh --seed"
seed migrate >/dev/null
seed db:seed >/dev/null || fail "db:seed exit code"
expect_user "db:seed creates Test User"
seed migrate:fresh --seed >/dev/null || fail "migrate:fresh --seed exit code"
expect_user "migrate:fresh --seed creates Test User"
rm -f "$SEED_DIR/database.sqlite"
seed migrate --seed >/dev/null || fail "migrate --seed exit code"
expect_user "migrate --seed creates Test User"
rm -f "$SEED_DIR/database.sqlite"

cd "$ROOT/examples/notes-app"
step "seeder: the notes-app seeder makes one user who owns 30 notes"
seed migrate >/dev/null
seed db:seed >/dev/null || fail "notes-app db:seed exit code"
seeded=$(sqlite3 "$SEED_DIR/database.sqlite" "select (select count(*) from users), (select count(*) from notes where user_id = (select id from users where email = 'test@example.com'))")
if [ "$seeded" = "1|30" ]; then echo "ok: 1 user, 30 notes"; else fail "the notes-app seeder: users|owned notes = $seeded"; fi
rm -f "$SEED_DIR/database.sqlite"

# The proofs seeder writes rows and then returns Err.
cd "$ROOT/examples/proofs"
step "seeder: an Err rolls back every row"
seed migrate >/dev/null
if seed db:seed >/dev/null; then fail "a failed db:seed exits 0"; else echo "ok: a failed db:seed exits 1"; fi
if [ "$(sqlite3 "$SEED_DIR/database.sqlite" "select count(*) from users")" = 0 ]; then echo "ok: no row"; else fail "rows outside the seeding transaction"; fi
rm -rf "$SEED_DIR"

# The host replaces route:list. A Roc route shows its name, or Closure when it has none.
cd "$ROOT/examples/example-app"
step "route:list"
if [ "$(APP_ENV=local roc main.roc route:list 2>&1)" = "$(cat "$ROOT/tests/routes/example-app.txt")" ]; then echo "ok: route:list"; else fail "route:list"; diff <(APP_ENV=local roc main.roc route:list 2>&1) "$ROOT/tests/routes/example-app.txt"; fi
FALLBACK_MIDDLEWARE=$(APP_ENV=local roc main.roc route:list --json 2>&1 | python3 -c 'import json, sys; print(" ".join(m for r in json.load(sys.stdin) if r["uri"] == "/{fallback}" for m in r["middleware"]))')
if printf '%s' "$FALLBACK_MIDDLEWARE" | grep -q StartSession && ! printf '%s' "$FALLBACK_MIDDLEWARE" | grep -q PreventRequestForgery; then echo "ok: the web fallback excludes PreventRequestForgery"; else fail "the web fallback middleware: $FALLBACK_MIDDLEWARE"; fi
cd "$ROOT/examples/proofs"
expect "route:list names a route" -G "$(APP_ENV=local roc main.roc route:list 2>&1)" "/users/{id} *┆ users.show "
ROUTES_JSON=$(APP_ENV=local roc main.roc route:list --json 2>&1)
expect "route:list --json adds a name" -G "$ROUTES_JSON" '"name":"users.show"'
expect "route:list --json adds a null name" -G "$ROUTES_JSON" '"name":null'
expect "route:list --json keeps the framework fields" -G "$ROUTES_JSON" '"middleware":\['

# Each case is an app that breaks rules. `roc check` must fail with the message in expected.txt.
for case in "$ROOT"/tests/check/*/; do
	cd "$case"
	step "check message: $(basename "$case")"
	if output=$(roc check --no-cache main.roc 2>&1); then
		fail "$(basename "$case") passed roc check"
		continue
	fi
	message=$(printf '%s\n' "$output" | sed -n '/The crash happened with this message:/,/^──/p' | sed -e '1,2d' -e '/^──/d' -e 's/^    //' | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')
	if [ "$message" = "$(cat expected.txt)" ]; then
		echo "same message"
	else
		fail "$(basename "$case") message"
		diff <(printf '%s\n' "$message") expected.txt
	fi
done

# A case with <case>.txt has a type error: `roc check` must fail and print that line.
# A case with no .txt must pass `roc check`.
cd "$ROOT/tests/compile"
for case in *.roc; do
	name=${case%.roc}
	if [ ! -f "$name.txt" ]; then
		step "compiles: $name"
		roc check --no-cache "$case" || fail "$name roc check"
		continue
	fi
	step "compile error: $name"
	if output=$(roc check --no-cache "$case" 2>&1); then
		fail "$name passed roc check"
	elif printf '%s\n' "$output" | grep -qF "$(cat "$name.txt")"; then
		echo "same error"
	else
		fail "$name error"
		printf '%s\n' "$output"
	fi
done

echo
if [ "$failed" = 0 ]; then echo "All suites passed."; else echo "A suite failed."; fi
exit "$failed"

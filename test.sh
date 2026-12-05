#!/bin/bash
# Runs every test suite of the platform and the example apps. Run ./build.sh first.
set -u
cd "$(dirname "$0")"
ROOT=$(pwd)
failed=0

step() { printf '\n== %s\n' "$*"; }
fail() { echo "FAILED: $*"; failed=1; }

for app in examples/*/; do
	cd "$ROOT/$app"
	step "$app: roc check"
	roc check App.roc || fail "$app roc check"
	step "$app: pure tests"
	roc test App.roc || fail "$app roc test"
	step "$app: feature tests"
	APP_ENV=testing roc App.roc test || fail "$app feature tests"
done

cd "$ROOT/examples/example-app"
step "the test gate refuses APP_ENV=local"
if APP_ENV=local roc App.roc test >/dev/null 2>&1; then fail "the test gate"; else echo "refused"; fi

# The framework migration commands on the example-app migrations. expected-schema.sql is the
# sqlite schema that the Rust example-app creates.
cd "$ROOT/examples/example-app"
MIGRATE_DIR=$(mktemp -d)
migrate() {
	APP_ENV=local DB_CONNECTION=sqlite DATABASE_URL="sqlite://$MIGRATE_DIR/database.sqlite?mode=rwc" roc App.roc "$@" 2>&1
}
expect_output() {
	if printf '%s\n' "$2" | grep -q "$3"; then echo "ok: $1"; else fail "$1"; printf '%s\n' "$2"; fi
}
step "migrations: migrate:status, migrate, migrate:fresh"
expect_output "status lists 3 pending" "$(migrate migrate:status)" "0001_01_01_000002_create_jobs_table *pending"
expect_output "migrate runs 3" "$(migrate migrate)" "3 migrations ran"
expect_output "batch 1" "$(migrate migrate:status)" "0001_01_01_000000_create_users_table *1 *ran"
expect_output "second migrate runs none" "$(migrate migrate)" "No pending migrations"
if [ "$(sqlite3 "$MIGRATE_DIR/database.sqlite" .schema)" = "$(cat "$ROOT/tests/migrate/expected-schema.sql")" ]; then echo "ok: schema"; else fail "schema"; fi
sqlite3 "$MIGRATE_DIR/database.sqlite" "insert into cache (key, value, expiration) values ('k', 'v', 0)"
expect_output "migrate:fresh runs 3" "$(migrate migrate:fresh)" "3 migrations ran"
if [ "$(sqlite3 "$MIGRATE_DIR/database.sqlite" "select count(*) from cache")" = 0 ]; then echo "ok: fresh tables"; else fail "fresh tables"; fi
step "migrations: commands that a Roc app cannot use"
if migrate make:migration create_posts_table >/dev/null; then fail "make:migration exit code"; else echo "ok: make:migration exits 1"; fi
if migrate schema:dump --prune --path "$MIGRATE_DIR/schema.sql" >/dev/null; then fail "schema:dump --prune exit code"; else echo "ok: schema:dump --prune exits 1"; fi
expect_output "schema:dump works" "$(migrate schema:dump --path "$MIGRATE_DIR/schema.sql")" "dumped"
rm -rf "$MIGRATE_DIR"

# The host replaces route:list. A Roc route shows its name, or Closure when it has none.
cd "$ROOT/examples/example-app"
step "route:list"
if [ "$(APP_ENV=local roc App.roc route:list 2>&1)" = "$(cat "$ROOT/tests/routes/example-app.txt")" ]; then echo "ok: route:list"; else fail "route:list"; diff <(APP_ENV=local roc App.roc route:list 2>&1) "$ROOT/tests/routes/example-app.txt"; fi
cd "$ROOT/examples/proofs"
expect_output "route:list names a route" "$(APP_ENV=local roc App.roc route:list 2>&1)" "/users/{id} *┆ users.show "
ROUTES_JSON=$(APP_ENV=local roc App.roc route:list --json 2>&1)
expect_output "route:list --json adds a name" "$ROUTES_JSON" '"name":"users.show"'
expect_output "route:list --json adds a null name" "$ROUTES_JSON" '"name":null'
expect_output "route:list --json keeps the framework fields" "$ROUTES_JSON" '"middleware":\['

# Each case is an app that breaks rules. `roc check` must fail with the message in expected.txt.
for case in "$ROOT"/tests/check/*/; do
	cd "$case"
	step "check message: $(basename "$case")"
	if output=$(roc check --no-cache App.roc 2>&1); then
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

echo
if [ "$failed" = 0 ]; then echo "All suites passed."; else echo "A suite failed."; fi
exit "$failed"

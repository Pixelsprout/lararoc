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

step "the database section adds the postgres connection"
# The host builds only the sqlite driver, so a defined postgres connection fails on its driver.
if APP_ENV=local APP_KEY="base64:$(head -c 32 /dev/urandom | base64)" DB_CONNECTION=sqlite \
	DATABASE_URL="sqlite://storage/app/database.sqlite?mode=rwc" roc App.roc migrate:status --database=postgres 2>&1 \
	| grep -q 'connection `postgres` uses an unsupported or disabled driver'; then
	echo "defined"
else
	fail "the postgres connection"
fi

step "a CORS preflight to /api/version"
"$ROOT/tests/cors/preflight.sh" || fail "the CORS preflight"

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

#!/bin/sh
# Builds fixture/out/bench.sqlite: the basic-crud-rust schema from its own migrations, then the fixture rows.
# The trials never write to this file. run.sh copies it before each server start.
set -eu
cd "$(dirname "$0")"
FIXTURE=$PWD
RUST_APP=$FIXTURE/../apps/vendor/basic-crud-rust

rm -rf out
mkdir -p out/public/posts
(
	cd "$RUST_APP"
	env -i PATH="$PATH" HOME="$HOME" APP_ENV=local APP_KEY="base64:YmVuY2htYXJrLWZpeHR1cmUta2V5LW5vdC1zZWNyZXQ=" \
		DB_CONNECTION=sqlite DATABASE_URL="sqlite://$FIXTURE/out/bench.sqlite?mode=rwc" LOG_LEVEL=warn \
		./target/release/basic-crud-rust migrate --force
)
python3 -I make_fixture.py out/bench.sqlite out/public/posts
sqlite3 out/bench.sqlite "SELECT 'posts', count(*) FROM posts; SELECT 'journal_mode', * FROM pragma_journal_mode;"

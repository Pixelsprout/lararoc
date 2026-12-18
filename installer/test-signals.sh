#!/bin/sh
# Run after building the native Host.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ln -s "$PWD/platform" "$tmp/platform"
installer/generate.sh
roc build installer/main.roc --output="$tmp/lararoc"
mkdir "$tmp/bin" "$tmp/apps"
for tool in roc sh dirname mkdir mktemp tar gzip cp mv rm cksum sleep; do
    ln -s "$(command -v "$tool")" "$tmp/bin/$tool"
done
cd "$tmp/apps"
export PATH="$tmp/bin"
../lararoc new demo --kit=roc-signals
cd demo
test -s public/signals/welcome.wasm
for module in runtime environment file-service handoffs startup worker; do
    test -s "public/signals/$module.mjs"
done
test -s public/signals/LICENSE
APP_ENV=testing roc main.roc test
sh signals.sh package
test -s signals.tar.gz

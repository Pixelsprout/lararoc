#!/bin/sh
# Run after building the native Host.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap '/bin/rm -rf "$tmp"' EXIT
ln -s "$PWD/platform" "$tmp/platform"
installer/generate.sh
roc build installer/main.roc --output="$tmp/lararoc"
mkdir "$tmp/bin" "$tmp/apps"
for tool in roc mktemp tar gzip cmp cp sleep grep; do
    ln -s "$(command -v "$tool")" "$tmp/bin/$tool"
done
cd "$tmp/apps"
export PATH="$tmp/bin"
../lararoc new demo --kit=roc-signals
cd demo
test ! -e signals.sh
grep -Fxq 'signals: roc run lararoc signals:watch' Procfile.dev
test -s public/signals/welcome.wasm
for module in runtime environment file-service handoffs startup worker; do
    test -s "public/signals/$module.mjs"
done
test -s public/signals/LICENSE
APP_ENV=testing roc main.roc test
cp frontend/main.roc "$tmp/main.roc"
echo 'broken =' >> frontend/main.roc
if ../../lararoc signals:build; then exit 1; fi
test -s public/signals/welcome.wasm
../../lararoc signals:watch > "$tmp/watch.log" 2>&1 &
watcher=$!
trap 'kill "$watcher" 2>/dev/null || true; /bin/rm -rf "$tmp"' EXIT
wait_for() {
    tries=0
    until grep -q "$1" "$tmp/watch.log"; do
        kill -0 "$watcher"
        tries=$((tries+1))
        if [ "$tries" -gt 180 ]; then return 1; fi
        sleep 1
    done
}
wait_for 'Build failed'
echo 'body { color: blue; }' >> frontend/signals.css
cp "$tmp/main.roc" frontend/main.roc
wait_for 'Built public/signals'
cmp frontend/signals.css public/signals/signals.css
kill "$watcher"
wait "$watcher" || true
trap '/bin/rm -rf "$tmp"' EXIT
(cd frontend && ../../../lararoc build)
test -x app
tar tzf signals.tar.gz | grep -Fx 'public/signals/welcome.wasm'
tar tzf signals.tar.gz | grep -Fx 'app'

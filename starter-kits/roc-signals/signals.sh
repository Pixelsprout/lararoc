#!/bin/sh
set -eu
cd "$(dirname "$0")"
root=$PWD
mkdir -p .signals public
if [ "${1:-}" = package ]; then
    roc check main.roc
    roc build main.roc --output=app
fi
build() (
    set -eu
    stage=$(mktemp -d "$root/.signals/build.XXXXXXXX")
    trap 'rm -rf "$stage"' EXIT
    out="$stage/assets"
    mkdir "$out"
    roc check frontend/main.roc
    roc build --target=wasm32 --opt=size --specialize=no frontend/main.roc --output="$out/welcome.wasm"
    cp vendor/roc-signals/0.10.1/* frontend/*.mjs "$out/"
    cp "$root/frontend/signals.css" "$out/"
    if [ -d "$root/public/signals" ]; then
        mv "$root/public/signals" "$stage/old"
    fi
    mv "$out" "$root/public/signals"
    echo "Built public/signals"
)

if [ "${1:-}" = watch ]; then
    last=
    while true; do
        now=$(cksum frontend/* signals.sh)
        if [ "$last" != "$now" ]; then
            last=$now
            sh signals.sh || echo "Build failed. Fix the source to retry." >&2
        fi
        sleep 1
    done
else
    build
    if [ "${1:-}" = package ]; then
        tar czf signals.tar.gz app public/signals
    fi
fi

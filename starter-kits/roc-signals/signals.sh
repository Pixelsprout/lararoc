#!/bin/sh
set -eu
cd "$(dirname "$0")"
root=$PWD
pin=b802d85ceba45eed440bc5aef1495a4d650ad3dc
mkdir -p .signals public
if [ "${1:-}" = package ]; then
    roc check main.roc
    roc build main.roc --output=app
fi
if [ ! -d .signals/source ]; then
    git clone --no-checkout "${SIGNALS_SOURCE:-https://github.com/lukewilliamboswell/roc-signals.git}" .signals/source
fi

build() (
    set -eu
    stage=$(mktemp -d "$root/.signals/build.XXXXXXXX")
    trap 'rm -rf "$stage"' EXIT
    git -C .signals/source archive "$pin" > "$stage/source.tar"
    cd "$stage"
    tar xf source.tar
    out="$stage/assets"
    mkdir -p "$out" platform/targets/wasm32
    mkdir examples/welcome
    cp "$root"/frontend/*.roc examples/welcome/
    zig build-obj platform/host/host.zig -target wasm32-freestanding -O ReleaseSmall -femit-bin=platform/targets/wasm32/host.wasm
    roc check "examples/welcome/main.roc"
    roc build --target=wasm32 --opt=size --specialize=no "examples/welcome/main.roc" --output="$out/welcome.wasm"
    cp platform/*.mjs "$root"/frontend/*.mjs LICENSE THIRD_PARTY_LICENSES.md "$out/"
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

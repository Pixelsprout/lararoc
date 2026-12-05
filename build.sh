#!/bin/sh
# Builds the host. It links no app.
# The host has its own target directory, because `panic = "unwind"` rebuilds every dependency.
set -eu
cd "$(dirname "$0")"
[ -d platform/targets/macos-sysroot ] || ./make-sysroot.sh

# The glue spec in glue/ is src/glue of the Roc source at commit 2dd7d7498c.
# A newer spec does not compile on Roc 0.1.0.
GLUE_OUT=$(mktemp -d)
trap 'rm -rf "$GLUE_OUT"' EXIT
roc glue glue/src/RustGlue.roc "$GLUE_OUT" platform/main.roc >/dev/null
cp "$GLUE_OUT/roc_platform_abi.rs" host/src/roc_platform_abi.rs

(cd host && cargo build --release --lib --locked)
mkdir -p platform/targets/arm64mac
cp host/target/release/libhost.a platform/targets/arm64mac/libhost.a

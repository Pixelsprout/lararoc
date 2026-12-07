#!/bin/sh
# Fetches and builds the three apps, then builds the fixture.
set -eu
BENCH=$(cd "$(dirname "$0")/.." && pwd)

"$BENCH/apps/fetch.sh"

(cd "$BENCH/apps/vendor/basic-crud-rust" && cargo build --release --locked)
(cd "$BENCH/apps/vendor/basic-crud-rust-pin" && cargo build --release --locked)

# go.mod asks for Go 1.27. With GOTOOLCHAIN=auto, an older go command downloads it.
(cd "$BENCH/apps/vendor/basic-crud-go" && go build -trimpath -o bench-server ./cmd/bench)

# ../build.sh always rewrites the glue file, and that starts a full LTO build of the host.
# Skip it when no host or platform source is newer than the host library.
REPO=$(cd "$BENCH/.." && pwd)
LIBHOST=$REPO/platform/targets/arm64mac/libhost.a
if [ ! -f "$LIBHOST" ] || [ -n "$(find "$REPO/host/src" "$REPO/host/Cargo.toml" "$REPO/host/Cargo.lock" "$REPO/platform" \
	-type f \( -name '*.rs' -o -name '*.roc' -o -name 'Cargo.*' \) -newer "$LIBHOST" | head -1)" ]; then
	"$REPO/build.sh"
fi
(cd "$BENCH/apps/lararoc-crud" && roc build main.roc --output=app)

"$BENCH/fixture/build.sh"

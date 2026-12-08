#!/bin/sh
# Prints the machine, the tool versions, the commits, and the binary and fixture checksums.
set -u
BENCH=$(cd "$(dirname "$0")/.." && pwd)
RUST_APP=$BENCH/apps/vendor/basic-crud-rust
GO_APP=$BENCH/apps/vendor/basic-crud-go
ROC_APP=$BENCH/apps/lararoc-crud

echo "date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "machine: $(sysctl -n machdep.cpu.brand_string), $(sysctl -n hw.ncpu) logical CPUs, $(($(sysctl -n hw.memsize) / 1073741824)) GiB"
echo "os: $(sw_vers -productName) $(sw_vers -productVersion) ($(uname -sr))"
echo "power: $(pmset -g batt | head -1)"
echo "oha: $(oha --version)"
echo "sqlite3 (fixture build): $(sqlite3 --version | cut -d' ' -f1)"
echo "python3: $(python3 --version)"
echo
echo "lararoc: $(git -C "$BENCH/.." rev-parse HEAD)$(git -C "$BENCH/.." diff --quiet HEAD -- host platform || echo ' (changed host or platform)')"
echo "lararoc Laravel Rust: $(grep -A2 'name = "laravel-rust"' "$BENCH/../host/Cargo.lock" | grep -E 'version|source' | tr -s ' \n' ' ')"
echo "lararoc host rustc: $(cd "$BENCH/../host" && rustc --version)"
echo "roc: $(roc version 2>/dev/null || roc --version)"
echo
echo "basic-crud-rust: $(git -C "$RUST_APP" rev-parse HEAD) + patches/basic-crud-rust-bench-route.patch"
echo "basic-crud-rust Laravel Rust: $(grep -A1 'name = "laravel-rust"' "$RUST_APP/Cargo.lock" | grep version | tr -s ' ')"
echo "basic-crud-rust rustc: $(cd "$RUST_APP" && rustc --version)"
echo "basic-crud-rust libsqlite3-sys: $(grep -A1 'name = "libsqlite3-sys"' "$RUST_APP/Cargo.lock" | grep version | tr -s ' ')"
echo "basic-crud-rust-pin: $(git -C "$BENCH/apps/vendor/basic-crud-rust-pin" rev-parse HEAD) + both patches"
echo "basic-crud-rust-pin Laravel Rust: $(grep -A2 'name = "laravel-rust"' "$BENCH/apps/vendor/basic-crud-rust-pin/Cargo.lock" | grep -E 'version|source' | tr -s ' \n' ' ')"
echo
echo "basic-crud-go: $(git -C "$GO_APP" rev-parse HEAD) + cmd/bench/main.go from apps/go-bench"
echo "basic-crud-go go.laravel.com: $(grep 'go.laravel.com ' "$GO_APP/go.mod" | tr -s '\t ' ' ')"
echo "basic-crud-go go: $(cd "$GO_APP" && go version)"
echo "basic-crud-go sqlite driver: $(grep -E 'sqlite' "$GO_APP/go.mod" | tr -s '\t ' ' ' | tr '\n' ';')"
echo
echo "sha256:"
shasum -a 256 "$RUST_APP/target/release/basic-crud-rust" "$BENCH/apps/vendor/basic-crud-rust-pin/target/release/basic-crud-rust" "$GO_APP/bench-server" "$ROC_APP/app" | sed "s|$BENCH/||"
echo "fixture dump: $(sqlite3 "$BENCH/fixture/out/bench.sqlite" .dump | shasum -a 256 | cut -d' ' -f1)"

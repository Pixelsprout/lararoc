#!/bin/sh
# Fetches basic-crud-rust (twice) and basic-crud-go into vendor/ at fixed commits, and adds the benchmark route to each.
# basic-crud-go has no licence, so this repository holds none of its code and no patch of its files.
# The script writes our own route file into the checkout instead.
set -eu
cd "$(dirname "$0")"

RUST_REPO=https://github.com/MrPunyapal/basic-crud-rust
RUST_SHA=4cf225a7359c73da985c2fa050aa99299b9c239e
GO_REPO=https://github.com/MrPunyapal/basic-crud-go
GO_SHA=3380d74ec358531fd9557bfeefe71e521dd29f33

# checkout DIR REPO SHA: clones once, then resets the files to SHA. Ignored build outputs stay.
checkout() {
	if [ ! -d "$1/.git" ]; then
		git clone --quiet "$2" "$1"
	fi
	if ! git -C "$1" cat-file -e "$3^{commit}" 2>/dev/null; then
		git -C "$1" fetch --quiet origin
	fi
	git -C "$1" checkout --quiet --force --detach "$3"
	git -C "$1" reset --quiet --hard "$3"
	git -C "$1" clean --quiet -fd
}

mkdir -p vendor
checkout vendor/basic-crud-rust "$RUST_REPO" "$RUST_SHA"
git -C vendor/basic-crud-rust apply "$PWD/patches/basic-crud-rust-bench-route.patch"

# The same app on the Laravel Rust that lararoc pins.
checkout vendor/basic-crud-rust-pin "$RUST_REPO" "$RUST_SHA"
git -C vendor/basic-crud-rust-pin apply "$PWD/patches/basic-crud-rust-bench-route.patch"
git -C vendor/basic-crud-rust-pin apply "$PWD/patches/basic-crud-rust-lararoc-pin.patch"

checkout vendor/basic-crud-go "$GO_REPO" "$GO_SHA"
mkdir -p vendor/basic-crud-go/cmd/bench
cp go-bench/main.go vendor/basic-crud-go/cmd/bench/main.go

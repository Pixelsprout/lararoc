#!/bin/sh
# Builds one Docker image for each app. Run fetch.sh first.
set -eu
cd "$(dirname "$0")/.."
root=$(cd ../.. && pwd)

# Set EXTRA_CA_FILE to a PEM file if your network intercepts TLS.
set --
if [ -n "${EXTRA_CA_FILE:-}" ]; then
	set -- --secret "id=extra_ca,src=$EXTRA_CA_FILE"
fi
docker build -q "$@" -f docker/laravel-rust.Dockerfile -t chirper-laravel-rust vendor/upstream/laravel-rust
docker build -q "$@" -f docker/laravel-rust.Dockerfile --build-arg LOCKED= -t chirper-laravel-rust-pin vendor/laravel-rust-pin
docker build -q "$@" -f docker/laravel-rust-musl.Dockerfile --build-arg LOCKED= -t chirper-laravel-rust-pin-musl vendor/laravel-rust-pin
docker build -q "$@" -f docker/laravel-php.Dockerfile --build-context scripts=docker -t chirper-laravel-php vendor/upstream/laravel-php

# The arm64musl host library must hold the current host. See README.md.
mkdir -p build/lararoc
(cd ../apps/lararoc-chirper && roc build main.roc --target=arm64musl --output="$root/bench/chirper/build/lararoc/chirper")
docker build -q -f docker/lararoc.Dockerfile -t chirper-lararoc build/lararoc

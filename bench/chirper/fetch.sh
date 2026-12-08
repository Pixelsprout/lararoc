#!/bin/sh
# Clones Laravel's benchmark repository into vendor/. The repository has no licence, so this
# directory holds none of its code: the pin copy is made by editing the clone.
set -eu
cd "$(dirname "$0")"

repo=https://github.com/laravel/laravel-framework-benchmarking-2026.git
commit=820bd6c
upstream=vendor/upstream

if [ ! -d "$upstream/.git" ]; then
	git clone -q "$repo" "$upstream"
fi
git -C "$upstream" fetch -q origin
git -C "$upstream" checkout -q --detach "$commit"

# laravel-rust-pin: the same app on the Laravel Rust that lararoc pins.
pin=vendor/laravel-rust-pin
rm -rf "$pin"
cp -R "$upstream/laravel-rust" "$pin"
rm -rf "$pin/target"
version=$(sed -n 's/^laravel-rust = { version = "=\{0,1\}\([^"]*\)".*/\1/p' ../../host/Cargo.toml | head -n 1)
patch=$(sed -n 's/^laravel-rust = { git = \(.*\) }$/\1/p' ../../host/Cargo.toml)
sed -i.orig "s/^laravel-rust = { version = \"[^\"]*\"/laravel-rust = { version = \"=$version\"/" "$pin/Cargo.toml"
printf '\n[patch.crates-io]\nlaravel-rust = { git = %s }\n' "$patch" >> "$pin/Cargo.toml"
rm "$pin/Cargo.toml.orig"
(cd "$pin" && cargo update -q -p laravel-rust)

printf 'upstream %s\n' "$(git -C "$upstream" rev-parse HEAD)"
grep -n '^laravel-rust' "$pin/Cargo.toml"

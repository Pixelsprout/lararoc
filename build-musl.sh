#!/bin/sh
# Builds the host for the arm64musl target (static Linux binaries), from macOS. Run ./build.sh first.
# Needs zig on PATH and the Rust target aarch64-unknown-linux-musl.
set -eu
cd "$(dirname "$0")"

# cargo's cc passes --target=aarch64-unknown-linux-musl, which zig cannot parse, so the wrapper drops it.
WRAP=$(mktemp -d)
trap 'rm -rf "$WRAP"' EXIT
zig=$(command -v zig)
cat > "$WRAP/cc" <<EOF
#!/bin/sh
for a do
	shift
	case "\$a" in --target=*) ;; *) set -- "\$@" "\$a" ;; esac
done
exec "$zig" cc -target aarch64-linux-musl "\$@"
EOF
printf '#!/bin/sh\nexec "%s" ar "$@"\n' "$zig" > "$WRAP/ar"
chmod +x "$WRAP/cc" "$WRAP/ar"

(cd host && CC_aarch64_unknown_linux_musl="$WRAP/cc" AR_aarch64_unknown_linux_musl="$WRAP/ar" \
	cargo build --release --lib --locked --target aarch64-unknown-linux-musl)
mkdir -p platform/targets/arm64musl
cp host/target/aarch64-unknown-linux-musl/release/libhost.a platform/targets/arm64musl/libhost.a

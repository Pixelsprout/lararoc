#!/bin/sh
# Builds the host for a static Linux target, from macOS. Run ./build.sh first.
#
#   ./build-musl.sh [arm64|x64]
#
# Needs zig on PATH and the Rust target aarch64-unknown-linux-musl or x86_64-unknown-linux-musl.
set -eu
cd "$(dirname "$0")"

case "${1:-arm64}" in
	arm64) ARCH=aarch64 ;;
	x64) ARCH=x86_64 ;;
	*) echo "usage: $0 [arm64|x64]" >&2; exit 2 ;;
esac
TARGET=$ARCH-unknown-linux-musl
OUT=platform/targets/${1:-arm64}musl

# Zig uses its own target and x86-64 CPU spellings.
WRAP=$(mktemp -d)
trap 'rm -rf "$WRAP"' EXIT
zig=$(command -v zig)
cat > "$WRAP/cc" <<EOF
#!/bin/sh
for a do
	shift
  case "\$a" in
    --target=*) ;;
    -march=x86-64) set -- "\$@" -march=x86_64 ;;
    *) set -- "\$@" "\$a" ;;
  esac
done
exec "$zig" cc -target $ARCH-linux-musl "\$@"
EOF
printf '#!/bin/sh\nexec "%s" ar "$@"\n' "$zig" > "$WRAP/ar"
chmod +x "$WRAP/cc" "$WRAP/ar"

ENV_TARGET=$(printf '%s' "$TARGET" | tr - _)
(cd host && env "CC_$ENV_TARGET=$WRAP/cc" "AR_$ENV_TARGET=$WRAP/ar" \
	cargo build --release --lib --locked --target "$TARGET")
mkdir -p "$OUT"
cp "host/target/$TARGET/release/libhost.a" "$OUT/libhost.a"

# The Roc link also needs musl's startup file, libc and libunwind. Rust's musl target ships them.
SELF=$(rustc --print sysroot)/lib/rustlib/$TARGET/lib/self-contained
cp "$SELF/rcrt1.o" "$SELF/libc.a" "$SELF/libunwind.a" "$OUT/"

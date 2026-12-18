#!/bin/sh
# Writes the two assets of a release to dist/VERSION. It publishes nothing.
#
#   ./release.sh VERSION
#
# Build the hosts first: ./build.sh, ./build-musl.sh arm64 and ./build-musl.sh x64.
# The installer names the platform by its release URL, so VERSION must be the tag you publish.
set -eu
cd "$(dirname "$0")"

VERSION=${1:?usage: $0 VERSION}
REPO=https://github.com/Pixelsprout/lararoc
OUT=dist/$VERSION

for host in arm64mac arm64musl x64musl; do
	[ -f "platform/targets/$host/libhost.a" ] || { echo "No $host host. Build the hosts first." >&2; exit 1; }
done

rm -rf "$OUT"
mkdir -p "$OUT/installer"

# The bundle needs every file under targets/, including macos-sysroot, which the arm64mac link reads.
(cd platform && roc bundle --output-dir "../$OUT" --compression 19 ./*.roc $(find targets -type f ! -name '.*' | sort))
PLATFORM=$(cd "$OUT" && ls ./*.tar.zst)
PLATFORM=${PLATFORM#./}

installer/generate.sh "$REPO/releases/download/$VERSION/$PLATFORM" "$VERSION"
(cd installer && roc bundle --output-dir "../$OUT/installer" --compression 19 main.roc Starter.roc Updater.roc Signals.roc assets/file_*)
# The install-command workflow finds the installer by this prefix. roc install still checks the hash after it.
INSTALLER=$(cd "$OUT/installer" && ls ./*.tar.zst)
mv "$OUT/installer/${INSTALLER#./}" "$OUT/installer-${INSTALLER#./}"
rmdir "$OUT/installer"

echo
echo "Release assets in $OUT:"
ls -l "$OUT"

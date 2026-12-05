#!/bin/sh
# Copies the framework stub files that the Roc link needs from the local SDK.
# Roc 0.1.0 cannot read the MacOSX27.2 stubs, so the default is MacOSX26.5.
set -eu
cd "$(dirname "$0")"
SDK=${1:-/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk}
R=platform/targets/macos-sysroot
rm -rf "$R"; mkdir -p "$R/usr/lib" "$R/System/Library/Frameworks"
cp "$SDK/usr/lib/libSystem.tbd" "$SDK/usr/lib/libobjc.A.tbd" "$R/usr/lib/"
cp -R "$SDK/usr/lib/system" "$R/usr/lib/system"
for f in CoreFoundation Security; do
  mkdir -p "$R/System/Library/Frameworks/$f.framework"
  cp -L "$SDK/System/Library/Frameworks/$f.framework/$f.tbd" "$R/System/Library/Frameworks/$f.framework/"
done

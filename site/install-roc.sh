#!/usr/bin/env bash
# Installs Roc 0.1.0 into .roc for the Vercel build, whose image has no Roc.
set -euo pipefail

cd "$(dirname "$0")/.."
version=0.1.0
asset=roc-linux_x86_64-$version.tar.gz
sha256=40f3e43f762dbf18597201739a6f645badcd05edbf9ea353805c5453a9336cfd

mkdir -p .roc
curl -fsSL -o ".roc/$asset" "https://github.com/roc-lang/roc/releases/download/$version/$asset"
echo "$sha256  .roc/$asset" | sha256sum -c -
tar -xzf ".roc/$asset" -C .roc --strip-components=1
.roc/roc version

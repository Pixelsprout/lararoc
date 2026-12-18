#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
exec python3 installer/generate.py "${1:-../../platform/main.roc}" "${2:-dev}"

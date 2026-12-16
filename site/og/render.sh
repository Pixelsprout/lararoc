#!/bin/sh
# Renders site/og/og.html to site/assets/og.jpg, the Open Graph image of every docs page. Needs Google Chrome.
set -eu
cd "$(dirname "$0")"
chrome=${CHROME:-"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"}
png=$(mktemp -d)/og.png
"$chrome" --headless --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
	--window-size=1200,630 --virtual-time-budget=2000 \
	--screenshot="$png" "file://$PWD/og.html" 2>/dev/null
sips -s format jpeg -s formatOptions 85 "$png" --out ../assets/og.jpg >/dev/null
rm -rf "$(dirname "$png")"
echo "Wrote site/assets/og.jpg"

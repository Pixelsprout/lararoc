#!/usr/bin/env bash
# Builds the home page into _site and the docs site into _site/docs. Run it from any directory.
set -euo pipefail

cd "$(dirname "$0")/.."
rm -rf _site
roc=roc
if [ -x .roc/roc ]; then roc=.roc/roc; fi
"$roc" test site/Page.roc
"$roc" test site/Home.roc
npm test --prefix site --silent
"$roc" site/main.roc
node site/highlight.mjs _site/docs
node site/highlight.mjs _site
mkdir -p _site/docs/assets/logo
cp -R site/assets/. _site/docs/assets/
# docs/logo holds the one copy of the logo files.
cp docs/logo/*.svg _site/docs/assets/logo/

pages=(_site/docs/*.html)
echo "Built ${#pages[@]} pages in _site/docs."

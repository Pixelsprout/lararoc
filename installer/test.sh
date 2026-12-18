#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
git ls-files examples/example-app | while read -r file; do
    rel=${file#examples/example-app/}
    case "$rel" in .env*) continue ;; esac
    cmp "$file" "starter-kits/inertia-react/$rel"
    case "$rel" in
        config/*|console/*|database/*|events/*|listeners/*|models/*|routes/Api.roc|routes/Channels.roc|tests/Api.roc)
            cmp "$file" "starter-kits/roc-signals/$rel" ;;
    esac
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/installer"
cp installer/generate.* installer/main.roc "$tmp/installer/"
cd "$tmp"
git init -q
mkdir -p starter-kits/third
echo 'app [application] { pf: platform "../../platform/main.roc" }' > starter-kits/third/main.roc
echo '{"name":"Third","description":"An extra kit.","setup":[["sh","-c","echo ready > setup.txt"]]}' > starter-kits/third/kit.json
git add starter-kits
installer/generate.sh test-platform.roc
grep -q 'Third' installer/Starter.roc
printf '1\nselected\ny\n' | roc installer/main.roc new
grep -q 'test-platform.roc' selected/main.roc
test ! -e selected/kit.json
grep -q ready selected/setup.txt

reject() {
    if "$@" >output 2>&1; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
}

roc installer/main.roc new scripted --kit third </dev/null
cmp selected/main.roc scripted/main.roc
roc installer/main.roc new explicit --kit="third" </dev/null
cmp selected/main.roc explicit/main.roc
echo keep > scripted/main.roc
reject roc installer/main.roc new scripted --kit third
grep -q keep scripted/main.roc
reject roc installer/main.roc new skipped --kit unknown
printf '0\n' | reject roc installer/main.roc new
printf '2\n' | reject roc installer/main.roc new
printf '1\n\n' | reject roc installer/main.roc new
printf '1\nskipped\nn\n' | reject roc installer/main.roc new
printf '1\nskipped\n' | reject roc installer/main.roc new
test ! -e skipped

mkdir starter-kits/another
cp starter-kits/third/main.roc starter-kits/another/
git add starter-kits
reject installer/generate.sh
grep -q 'missing kit.json' output
echo '{"name":"Other","description":" "}' > starter-kits/another/kit.json
git add starter-kits
reject installer/generate.sh
grep -q 'description' output
cp starter-kits/third/kit.json starter-kits/another/
reject installer/generate.sh
grep -q 'duplicate name' output

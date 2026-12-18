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
cp installer/generate.* installer/main.roc installer/Updater.roc installer/Signals.roc "$tmp/installer/"
cd "$tmp"
git init -q
mkdir -p starter-kits/third
echo 'app [application] { pf: platform "../../platform/main.roc" }' > starter-kits/third/main.roc
echo '{"name":"Third","description":"An extra kit.","setup":[["sh","-c","echo ready > setup.txt"]]}' > starter-kits/third/kit.json
git add starter-kits
installer/generate.sh test-platform.roc 1.2.3
test "$(roc installer/main.roc version)" = "lararoc 1.2.3"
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

# Use a local npm script so this also tests build without downloading Vite.
mkdir vite
head -1 installer/main.roc > vite/main.roc
echo 'main! = |_| Ok({})' >> vite/main.roc
touch vite/vite.config.ts
echo '{"scripts":{"build":"echo built > assets.txt"}}' > vite/package.json
(cd vite && roc ../installer/main.roc build)
test -x vite/app
grep -qx built vite/assets.txt
echo '{"scripts":{"build":"exit 1"}}' > vite/package.json
(cd vite && reject roc ../installer/main.roc build)

# Supply release metadata locally so the update test never contacts GitHub.
head -1 installer/main.roc > installer/CheckUpdate.roc
cat >> installer/CheckUpdate.roc <<'ROC'
import Updater

main! = |_| {
	release = { tag_name: "0.3.0", assets: [{ name: "installer-2R4sMhnQmm1Q1eswufnGw2zM9YL5K87Q3xH2j3cDFxEn.tar.zst" }] }
	match Updater.install!("0.1.0", release) {
		Ok({}) => Ok({})
		Err(_) => Err(Exit(1))
	}
}
ROC
roc build installer/CheckUpdate.roc --output=check-update
export ROC_INSTALL_DIR="$tmp/roc installs"
current="$ROC_INSTALL_DIR/0.1.0/lararoc"
mkdir -p "$current" bin
echo original > "$current/marker"
cat > bin/roc <<'SH'
#!/bin/sh
set -eu
entry="$ROC_INSTALL_DIR/0.1.0/lararoc"
case "$1" in
    install)
        test "$2" = lararoc
        test "$3" = "https://github.com/Pixelsprout/lararoc/releases/download/0.3.0/installer-2R4sMhnQmm1Q1eswufnGw2zM9YL5K87Q3xH2j3cDFxEn.tar.zst"
        mkdir -p "$entry/source"
        printf 'roc-install-manifest 2\nkind executable\nurl %s:%s\n' "${#3}" "$3" > "$entry/install.manifest"
        echo 'roc_version = "0.1.0"' > "$entry/source/Starter.roc"
        echo updated > "$entry/marker"
        ;;
    run) test "$2 $3" = 'lararoc help' && test -f "$entry/marker" && test "$CHECK" = pass ;;
    *) exit 1 ;;
esac
SH
chmod +x bin/roc
export PATH="$tmp/bin:$PATH" CHECK=fail
echo unrelated > "$current/install.manifest"
reject ./check-update
grep -q unrelated "$current/install.manifest"
old=https://github.com/Pixelsprout/lararoc/releases/download/0.1.0/installer-old.tar.zst
printf 'roc-install-manifest 2\nkind executable\nurl %s:%s\n' "${#old}" "$old" > "$current/install.manifest"
reject ./check-update
grep -q original "$current/marker"
CHECK=pass ./check-update
grep -q updated "$current/marker"
grep -q original "$ROC_INSTALL_DIR/0.1.0/.lararoc-before-0.3.0/marker"
./check-update | grep -q 'already installed'

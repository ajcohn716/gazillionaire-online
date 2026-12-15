#!/usr/bin/env bash
# Verify a local source kit without changing the checkout's generated source.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
source tools/paths.sh
name=gazillionaire-online-0.1.0-alpha.1
python3 tools/package_online.py
out=$ROOT/build/releases
work=$(mktemp -d "$ROOT/build/kit-XXXXXX")
trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$work"' EXIT
cp "$out/$name.tar.gz" "$work/first"
python3 tools/package_online.py
cd "$out"
cmp "$work/first" "$name.tar.gz"
sha256sum -c "$name.tar.gz.sha256"
tar -tzf "$name.tar.gz" | cut -d/ -f2- | diff -u "$ROOT/tools/online-files.txt" -
tar -xzf "$name.tar.gz" -C "$work"
cd "$work/$name"
ln -s "$ROOT/sdk" sdk
mkdir -p .local-data
ln -s "$DATA/original" .local-data/original
ln -s "$DATA/assets" .local-data/assets
export GAZ_DATA_DIR="$PWD/.local-data"
tools/build-online.sh --reuse-assets
test -s build/client/GazOnline.swf
test -s build/server/Dedicated.swf
test -s build/Gazillionaire.swf
echo "PASS reproducible archive and isolated build"

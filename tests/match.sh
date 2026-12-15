#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
source tools/paths.sh
source tools/muted-tests.sh
export WINEPREFIX="$PWD/build/wine-match" WINEDEBUG=-all
unset WAYLAND_DISPLAY
SDK="$ROOT/sdk"
OUT=$PWD/build/match
if [[ ${1:-} == rare || ${1:-} == decisions || ${1:-} == positive || ${1:-} == extend ]]; then OUT="$OUT-$1"; export WINEPREFIX="$WINEPREFIX-$1"; fi
if [[ ${1:-} == views ]]; then OUT="$OUT-views"; export WINEPREFIX="$WINEPREFIX-views"; fi
if [[ ${GAZ_STEAM_TEST:-0} == 1 ]]; then OUT="$OUT-steam"; export WINEPREFIX="$WINEPREFIX-steam"; fi
mkdir -p "$OUT"
ln -sfn "$DATA/original/swf" "$OUT/SWF"
ln -sfn "$DATA/original/resources" "$OUT/resources"
ln -sfn "$DATA/assets/audio" "$OUT/MP3"
ln -sfn "$DATA/assets/images" "$OUT/PNG"
if [[ ${1:-} == original-actions ]]; then
    cp "$DATA/original/Gazillionaire.swf" "$OUT/Online.swf"
else
    cp build/Online.swf "$OUT/"
fi
sed 's/gazprobe/gazmatchhost/g;s|build/probe.swf|Host.swf|;s/width>64/width>760/;s/height>64/height>570/' tools/difftest/probe-app.xml > "$OUT/app.xml"
FLEX_HOME=$SDK AIR_HOME=$SDK "$SDK/bin/amxmlc" -debug=true -target-player=32.0 -swf-version=43 -source-path+="$ROOT/multiplayer" -source-path+="$ROOT/multiplayer/match" -output "$OUT/Host.swf" tests/match/Host.as
if [[ ${1:-} == network ]]; then
    FLEX_HOME=$SDK AIR_HOME=$SDK "$SDK/bin/amxmlc" -debug=true -target-player=32.0 -swf-version=43 -source-path+="$ROOT/multiplayer" -output "$OUT/Peer.swf" tests/match/Peer.as
    exec xvfb-run -a -s "-screen 0 1024x768x24 -nolisten tcp" python3 tests/match/run.py
fi
cd "$OUT"
if [[ ${1:-} == rare || ${1:-} == decisions || ${1:-} == positive || ${1:-} == extend || ${1:-} == views ]]; then touch "$1" views; fi
if [[ ${1:-} == *actions ]]; then touch actions; else unlink actions 2>/dev/null || true; fi
exec xvfb-run -a -s '-screen 0 1024x768x24 -nolisten tcp' timeout 150 wine "$SDK/bin/adl.exe" -profile extendedDesktop app.xml

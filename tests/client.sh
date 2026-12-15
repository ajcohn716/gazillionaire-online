#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/muted-tests.sh
unset WAYLAND_DISPLAY
export WINEPREFIX="$PWD/build/wine-client" WINEDEBUG=-all
export ADL=$PWD/sdk/bin/adl.exe
tools/build-client.sh smoke
cd build/client-test
umask 077
work=$(mktemp -d "$PWD/run-XXXXXX")
trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$work"' EXIT
export limit=60
if [[ ${1:-} == full ]]; then
    touch "$work/full"
    export limit=1200
fi
for seat in host guest; do
    mkdir "$work/$seat"
    ln -s "$PWD"/{GazOnline.swf,Online.swf,SWF,PNG,MP3,resources} "$work/$seat/"
    sed "s|<id>GazOnline|<id>GazOnline$seat$$|" app.xml > "$work/$seat/app.xml"
done
xvfb-run -a -s "-screen 0 1024x768x24 -nolisten tcp" bash -ec '
    (cd "$1/host"; timeout -k 3 "$limit" wine "$ADL" -profile extendedDesktop app.xml) >host.log 2>&1 &
    h=$!
    (cd "$1/guest"; timeout -k 3 "$limit" wine "$ADL" -profile extendedDesktop app.xml) >guest.log 2>&1 &
    g=$!
    rc=0; wait "$h" || rc=1; wait "$g" || rc=1; exit "$rc"
' _ "$work"
grep 'UI PASS true' host.log
grep 'UI PASS false' guest.log
if [[ ${1:-} == full ]]; then
    python3 ../../tests/match/check_transitions.py host.log
fi

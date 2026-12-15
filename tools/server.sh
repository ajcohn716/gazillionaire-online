#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
source tools/paths.sh
state=${GAZ_STATE_DIR:-$ROOT/build/dedicated}
[[ $state == /* && $EUID != 0 ]] || { echo 'Use an absolute state directory and a non-root account.' >&2; exit 2; }
umask 077
case "${1:-}" in
    status)
        [[ -f $state/status.json ]] || exit 1
        find "$state/status.json" -mmin -0.2 -print -quit | grep -q . || exit 1
        cat "$state/status.json"; exit ;;
    stop) touch "$state/stop"; exit ;;
    run) ;;
    *) echo 'Usage: tools/server.sh run|status|stop' >&2; exit 2 ;;
esac
mkdir -p "$state"
[[ -O $state && ! -L $state && $(stat -c %a "$state") == 700 ]] || { echo 'Private directory (0700) required' >&2; exit 2; }
exec 9>"$state/server.lock"
flock -n 9 || { echo 'State directory already in use' >&2; exit 1; }
cd "$state"
for f in stop seats status.json; do if [[ -f $f ]]; then unlink "$f"; fi; done
players=${GAZ_PLAYERS:-2}
level=${GAZ_LEVEL:-2}
[[ $players =~ ^[2-6]$ && $level =~ ^[2-6]$ ]] || { echo 'Players and level must be 2 through 6' >&2; exit 2; }
printf '%s %s' "$players" "$level" >setup.txt
cp "$ROOT"/build/server/{app.xml,Dedicated.swf} "$ROOT/build/Online.swf" .
ln -sfn "$DATA/original/swf" SWF
ln -sfn "$DATA/original/resources" resources
ln -sfn "$DATA/assets/audio" MP3
ln -sfn "$DATA/assets/images" PNG
source "$ROOT/tools/muted-tests.sh"
unset WAYLAND_DISPLAY
export WINEPREFIX="$state/wine" WINEDEBUG=-all
trap 'touch stop' TERM INT
xvfb-run -a -s '-screen 0 1024x768x24 -nolisten tcp' wine "$ROOT/sdk/bin/adl.exe" -profile extendedDesktop app.xml >>air.log 2>&1 9>&- &
pid=$!
rc=0
wait "$pid" || rc=$?
if kill -0 "$pid" 2>/dev/null; then wait "$pid" && rc=0 || rc=$?; fi
for f in seats status.json; do if [[ -f $f ]]; then unlink "$f"; fi; done
exit "$rc"

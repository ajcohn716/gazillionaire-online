#!/usr/bin/env bash
# Exercise the normal client without injecting any ActionScript test code.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/muted-tests.sh
unset WAYLAND_DISPLAY
export WINEPREFIX="$PWD/build/wine-lobby" WINEDEBUG=-all
export GAZ_COMPAT_DATA="$PWD/build/proton-lobby"
tools/build-client.sh
xvfb-run -a -s '-screen 0 1024x768x24 -nolisten tcp' bash -ec '
    tools/play-online.sh >build/client-lobby.log 2>&1 &
    pid=$!
    trap "kill $pid 2>/dev/null || true" EXIT
    window=$(timeout 60 xdotool search --sync --onlyvisible --name "Gazillionaire Online" | head -1)
    sleep 2
    # Create lobby, then Copy on the 900x680 AIR window.
    xdotool mousemove --window "$window" 315 237 click 1
    for i in {1..25}; do
        sleep 1
        if grep -q "Error #" build/client-lobby.log; then
            tail -10 build/client-lobby.log >&2
            exit 1
        fi
        # Wait for the embedded game to return control of the window.
        xdotool getwindowgeometry "$window" | grep -q "Geometry: 900x680" || continue
        xdotool mousemove --window "$window" 839 175 sleep 0.15 click 1
        if timeout 2 xclip -selection clipboard -o 2>/dev/null | python3 tests/lobby-seat.py; then
            exit 0
        fi
    done
    echo "No usable guest invitation from the normal client" >&2
    exit 1
'

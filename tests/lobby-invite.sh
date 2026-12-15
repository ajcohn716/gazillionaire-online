#!/usr/bin/env bash
# Drive the normal lobby with fictional friends and a real local AIR guest seat.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/muted-tests.sh
unset WAYLAND_DISPLAY
export WINEPREFIX="$PWD/build/wine-invite" WINEDEBUG=-all PYTHONPATH="$PWD/tools"
tools/build-client.sh
LOBBY_TEST=$(mktemp -d "$PWD/build/invite-XXXXXX")
export LOBBY_TEST
trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$LOBBY_TEST"' EXIT
xvfb-run -a -s '-screen 0 1024x768x24 -nolisten tcp' bash -ec '
    python3 -c "import lobby_host; lobby_host.launch(lobby_host.ROOT/\"tests/lobby-invite.py\")" >build/invite-ui.log 2>&1 &
    pid=$!
    trap "kill $pid 2>/dev/null || true" EXIT
    win=$(timeout 60 xdotool search --sync --onlyvisible --name "Gazillionaire Online" | head -1)
    lobby_click() { xdotool mousemove --window "$win" "$1" "$2" click 1; }
    sleep 2
    lobby_click 315 237
    for i in {1..20}; do
        sleep 1
        if [[ -e $LOBBY_TEST/listed ]]; then break; fi
        lobby_click 214 175
    done
    test -e "$LOBBY_TEST/listed"
    lobby_click 557 175
    sleep .5
    lobby_click 473 203
    sleep .5
    lobby_click 766 175
    for i in {1..10}; do
        sleep .5
        if [[ -e $LOBBY_TEST/passed ]]; then
            echo "PASS selected friend and readied seat 2 without clipboard"
            exit 0
        fi
    done
    exit 1
'

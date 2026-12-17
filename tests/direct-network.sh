#!/usr/bin/env bash
# Linux AIR host and Windows Python/AIR guest. No interfaces on the real LAN.
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
unset WAYLAND_DISPLAY
source tools/muted-tests.sh
export WINEDEBUG=-all
screen=(-a -s '-screen 0 1024x768x24 -nolisten tcp')
window() { timeout 60 xdotool search --sync --onlyvisible --name "Gazillionaire Online" | head -1; }
click() { xdotool mousemove --window "$win" "$1" "$2" click 1; }
expect() {
    for i in {1..20}; do
        sleep 1
        import -window "$win" "$work/$1.png"
        tesseract "$work/$1.png" "$work/$1" 2>/dev/null
        if grep -Eiq "$2" "$work/$1.txt"; then return; fi
    done
    echo "Missing $1 screen" >&2
    exit 1
}
case ${1:-} in
    '')
        test -f build/direct-windows/build/windows/GazOnline.swf
        test -f build/client/GazOnline.swf
        work=$(mktemp -d "$PWD/build/net.XXXXXXXX")
        export work
        trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$work"' EXIT
        unshare -Urn xvfb-run "${screen[@]}" bash tests/direct-network.sh host
        exit ;;
    guest)
        export WINEPREFIX="$PWD/build/wine-direct-guest"
        trap 'wineserver -k || true' EXIT
        for i in {1..100}; do test ! -s "$work/code" || break; sleep 1; done
        wine build/direct-windows/python/python.exe -X utf8 -u build/direct-windows/tools/direct.py join < "$work/code" &
        win=$(window)
        expect guest 'Guest.*Connected'
        click 56 434
        expect ready 'Guest.*Ready'
        touch "$work/ready"
        expect waiting 'Waiting for your turn'
        exit ;;
    host)
        ip link set lo up
        unshare -n sleep 180 &
        n=$!
        trap 'kill "$n" 2>/dev/null || true' EXIT
        sleep .3
        ip link add gzhost type veth peer name gzguest
        ip link set gzguest netns "$n"
        ip addr add 10.63.1.1/24 dev gzhost
        ip link set gzhost up
        other() { nsenter -t "$n" -n -- "$@"; }
        other ip link set lo up
        other ip addr add 10.63.1.2/24 dev gzguest
        other ip link set gzguest up ;;
    *) exit 1 ;;
esac
export WINEPREFIX="$PWD/build/wine-direct-host"
other xvfb-run "${screen[@]}" bash tests/direct-network.sh guest < /dev/null &
pid=$!
trap 'wineserver -k || true; kill "$n" "$pid" 2>/dev/null || true' EXIT
echo 10.63.1.1:27650 | python3 -u tools/direct.py host &
win=$(window)
sleep 2
click 315 237
for i in {1..20}; do
    sleep 1
    click 839 175
    if timeout 2 xclip -selection clipboard -o > "$work/pending" 2>/dev/null &&
        grep -q '^GZ1-10\.63\.1\.1:27650-' "$work/pending"; then
        mv "$work/pending" "$work/code"
        break
    fi
done
test -s "$work/code"
for i in {1..90}; do test ! -e "$work/ready" || break; sleep 1; done
test -e "$work/ready"
expect host 'Guest.*Ready'
click 56 434
sleep 2
click 166 434
expect start 'Planets'
wait "$pid"
echo 'PASS direct TCP over virtual Ethernet, Windows guest joined and readied, host started Week 1'

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/muted-tests.sh
export WINEPREFIX="$PWD/build/wine-market" WINEDEBUG=-all
unset WAYLAND_DISPLAY
exec xvfb-run -a python3 tests/market.py

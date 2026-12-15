#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export WINEPREFIX="${WINEPREFIX:-$PWD/build/wine-online}" WINEDEBUG="${WINEDEBUG:--all}"
adl=$PWD/sdk/bin/adl.exe
cd build/client
descriptor=app.xml
if [[ ${1:-} == second ]]; then descriptor=second.xml; fi
exec wine "$adl" -profile extendedDesktop "$descriptor"

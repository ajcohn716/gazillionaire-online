#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export WINEPREFIX="${WINEPREFIX:-$PWD/build/wine-online}" WINEDEBUG="${WINEDEBUG:--all}"
adl=$PWD/sdk/bin/adl.exe
cd build/client
descriptor=app.xml
if [[ ${1:-} == second ]]; then descriptor=second.xml; fi
if [[ -n ${GAZ_PROTON:-} ]]; then
    export STEAM_COMPAT_CLIENT_INSTALL_PATH="${STEAM_COMPAT_CLIENT_INSTALL_PATH:-$HOME/.local/share/Steam}"
    export STEAM_COMPAT_DATA_PATH="${GAZ_COMPAT_DATA:-$PWD/../proton-online}"
    mkdir -p "$STEAM_COMPAT_DATA_PATH"
    unset WINEPREFIX
    exec "$GAZ_PROTON" run "$adl" -profile extendedDesktop "$descriptor"
fi
exec wine "$adl" -profile extendedDesktop "$descriptor"

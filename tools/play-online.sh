#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export WINEPREFIX="${WINEPREFIX:-$PWD/build/wine-online}" WINEDEBUG="${WINEDEBUG:--all}"
adl=$PWD/sdk/bin/adl.exe
cd build/client
descriptor=app.xml
if [[ ${1:-} == second ]]; then descriptor=second.xml; fi
args=()
if [[ ${1:-} == first && -x ../steam/gaz_probe && -f ../steam/steam_appid.txt ]]; then
    exec python3 ../../tools/lobby_host.py
fi
if [[ ${1:-} == steam || ${1:-} == direct || ${1:-} == hosting || ${1:-} == lobby ]]; then
    [[ $# == 3 && $2 =~ ^[1-9][0-9]{3,4}$ && $3 =~ ^[a-f0-9]{48}$ ]] || exit 2
    args=(-- "$1" "$2" "$3")
fi
if [[ -n ${GAZ_PROTON:-} ]]; then
    export STEAM_COMPAT_CLIENT_INSTALL_PATH="${STEAM_COMPAT_CLIENT_INSTALL_PATH:-$HOME/.local/share/Steam}"
    export STEAM_COMPAT_DATA_PATH="${GAZ_COMPAT_DATA:-$PWD/../proton-online}"
    mkdir -p "$STEAM_COMPAT_DATA_PATH"
    unset WINEPREFIX
    exec "$GAZ_PROTON" run "$adl" -profile extendedDesktop "$descriptor" "${args[@]}"
fi
exec wine "$adl" -profile extendedDesktop "$descriptor" "${args[@]}"

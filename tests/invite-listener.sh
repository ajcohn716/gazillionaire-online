#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
unset WAYLAND_DISPLAY
source tools/muted-tests.sh
export WINEPREFIX="$PWD/build/wine-invite"
umask 077
work=$(mktemp -d "$PWD/build/invite-listener-XXXXXX")
trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$work"' EXIT
export INVITE_FIXTURE="$work" HOME="$work" XDG_CONFIG_HOME="$work" XDG_DATA_HOME="$work"
cat > "$work/probe" <<'PROBE'
#!/bin/sh
set -eu
test "$#" = 1 && test "$1" = seat-listen || exit 4
read -r token
test "${#token}" = 48
echo "ipc=12345"
echo "Listening for Steam invitations"
while ! test -e "$INVITE_FIXTURE/accept"; do sleep .1; done
mv "$INVITE_FIXTURE/accept" "$INVITE_FIXTURE/handled"
echo 'Invitation accepted from expected Steam friend'
echo 'ipc=33333'
echo 'Verified lobby owner'
echo 'route=local relayPOP=none flags=12'
echo 'ipc=12345'
echo 'ipc=12345'
sleep .25
PROBE
mcs -sdk:4.6.2 -main:InviteLauncherTest -define:STEAM_TEST -r:System.Windows.Forms -r:System.Drawing \
    -r:System.IO.Compression -r:System.IO.Compression.FileSystem -out:"$work/Listener.exe" \
    -resource:"$work/probe",probe -resource:"${STEAM_TEST_DLL:-build/steam-win/steam_api64.dll}",steam64 \
    -resource:LICENSE,llvmLicense tools/WindowsSetup.cs tools/SteamSetup.cs tests/InviteLauncherTest.cs
xvfb-run -a -s '-screen 0 1024x768x24 -nolisten tcp' mono "$work/Listener.exe"

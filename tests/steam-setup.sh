#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
mcs -sdk:4.6.2 -main:SteamSetupTest -define:STEAM_TEST -r:System.Windows.Forms -r:System.Drawing \
    -r:System.IO.Compression -r:System.IO.Compression.FileSystem -out:build/SteamSetupTest.exe \
    tools/WindowsSetup.cs tools/SteamSetup.cs tests/SteamSetupTest.cs
mono build/SteamSetupTest.exe "$@"
c++ -std=c++17 -Wall -Wextra -Werror tests/steam-loopback.cpp -o build/steam-loopback
build/steam-loopback

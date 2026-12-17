#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 tools/package_windows.py
mcs -sdk:4.6.2 -main:SetupTest -r:System.Windows.Forms -r:System.Drawing -r:System.IO.Compression \
    -r:System.IO.Compression.FileSystem -resource:build/wizard.zip,kit \
    -out:build/SetupTest.exe tools/WindowsSetup.cs tests/WindowsSetupTest.cs
mono build/SetupTest.exe "$@"

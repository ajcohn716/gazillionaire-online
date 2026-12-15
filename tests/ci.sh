#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 -m compileall -q tools tests
python3 -m unittest discover -s tools/code_match -p 'test_*.py'
tests/draft.sh
python3 tools/package_online.py
tests/windows-setup.sh
tests/steam-setup.sh "$@"
if [[ $# == 1 ]]; then
    installer=$(realpath "$1")
    resources=$(mktemp -d "$PWD/build/resources.XXXXXXXX")
    trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$resources"' EXIT
    (cd "$resources" && monodis --mresources "$installer")
    python3 - "$resources/kit" <<'PY'
import sys
from zipfile import ZipFile

with ZipFile('build/wizard.zip') as expected, ZipFile(sys.argv[1]) as actual:
    if actual.namelist() != expected.namelist():
        raise SystemExit('Unexpected wizard file list')
    for name in expected.namelist():
        if expected.read(name) != actual.read(name):
            raise SystemExit(f'Wizard payload differs from checkout at {name}')
PY
    STEAM_TEST_DLL="$resources/steam64" tests/invite-listener.sh
fi

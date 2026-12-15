#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -n ${JAVA_HOME:-} ]]; then export PATH="$JAVA_HOME/bin:$PATH"; fi
tools/bootstrap.sh "$@"
tools/build.sh online
tools/build-client.sh
tools/build-server.sh
python3 tools/action_coverage.py

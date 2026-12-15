#!/usr/bin/env bash
# Rebuild and compare against the measured upstream application.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
source tools/paths.sh
if [[ -n ${JAVA_HOME:-} ]]; then export PATH="$JAVA_HOME/bin:$PATH"; fi
export FFDEC_JAR="${FFDEC_JAR:-/usr/share/java/ffdec/ffdec.jar}"
if [[ ${1:-} == --reuse-assets ]]; then
    python3 tools/export_source.py
else
    tools/export_all.sh "$@"
fi
if [[ ! -x sdk/bin/amxmlc || ! -x sdk/bin/adl.exe ]]; then tools/fetch_sdk.sh; fi
tools/build.sh
python3 tools/measure_code.py --ffdec-jar "$FFDEC_JAR"
python3 - <<'PY'
import json
from pathlib import Path
expected = json.loads(Path("docs/reference/code_match_report.json").read_text())
actual = json.loads(Path("build/code_match/report.json").read_text())
# Flex emits build-specific metadata. Compare all provenance and method
# measurements except the digest of the newly packaged container.
for key in expected:
    if key != "rebuilt_sha256" and actual[key] != expected[key]:
        raise SystemExit(f"Baseline mismatch: {key}")
print("Strict baseline verified")
PY

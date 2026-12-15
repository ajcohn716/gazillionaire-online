#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
for mode in original-actions actions; do
    tests/match.sh "$mode" >"build/$mode.log" 2>&1
    grep '^PASS finance' "build/$mode.log"
    # Ignore the fixture-only AI and draw counters. Both runners assert the
    # same exact balances, volume, storage, restored inventory and fare.
    awk '/^step / {print $1,$2,$3,$4,$5,$6,$7,$8,$11}' "build/$mode.log" >"build/$mode.steps"
    test "$(wc -l <"build/$mode.steps")" -eq 127
done
diff -u build/original-actions.steps build/actions.steps

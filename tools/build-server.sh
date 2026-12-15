#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
sdk=$PWD/sdk
mkdir -p build/server
cp multiplayer/server/Dedicated.as build/server/
sed 's/gazprobe/gazdedicated/g;s|build/probe.swf|Dedicated.swf|;s/width>64/width>760/;s/height>64/height>570/' tools/difftest/probe-app.xml >build/server/app.xml
FLEX_HOME="$sdk" AIR_HOME="$sdk" "$sdk/bin/amxmlc" -debug=true -target-player=32.0 -swf-version=43 \
    -source-path+="$PWD/multiplayer" -source-path+="$PWD/multiplayer/match" \
    -output build/server/Dedicated.swf build/server/Dedicated.as

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
source tools/paths.sh
out=$ROOT/build/client
if [[ ${1:-} == smoke ]]; then out=$ROOT/build/client-test; if [[ ${2:-} == resume ]]; then out=$ROOT/build/client-resume; fi; fi

# Flex derives the MXML package from its path relative to the source root.
# Compile both clients in the default package, where the game declares its
# internal startup fields. Compiling multiplayer/ui directly creates ui::GazOnline.
mkdir -p "$out/src"
src="$out/src/GazOnline.mxml"
cp multiplayer/ui/{Client.as,LobbySteam.as,GazOnline.mxml} "$out/src/"
if [[ ${1:-} == smoke ]]; then
    cp tests/match/{Smoke,Strategy}.as "$out/src/"
    # Only the disposable smoke build receives the scripted seat and seed hook.
    sed -i -e 's/TurnAuthority(app,0,/TurnAuthority(app,fixtureSeed,/' \
        -e '/revision = int(f\[2\]);/a\            currentView = f.slice(2);' \
        -e '/clearPanel(page\[0\]);/a\            currentActions = page[2];' \
        -e 's/setTimeout(poll,700)/setTimeout(poll,fixtureSeed ? 75 : 700)/' "$out/src/Client.as"
    sed -e 's/openMenu()/openMenu(); beginSmoke()/' -e '/Script source="Client.as"/a\    <mx:Script source="Smoke.as"/>' multiplayer/ui/GazOnline.mxml > "$src"
fi
sdk=$ROOT/sdk
ln -sfn "$DATA/original/swf" "$out/SWF"
ln -sfn "$DATA/original/resources" "$out/resources"
ln -sfn "$DATA/assets/audio" "$out/MP3"
ln -sfn "$DATA/assets/images" "$out/PNG"
cp build/Online.swf "$out/"
sed 's/Gazillionaire/GazOnline/g;s/760/900/;s/570/680/' tools/app.xml > "$out/app.xml"
sed 's|<id>GazOnline</id>|<id>GazOnlineSecond</id>|' "$out/app.xml" > "$out/second.xml"
JAVA_TOOL_OPTIONS=-Djava.awt.headless=true FLEX_HOME="$sdk" AIR_HOME="$sdk" "$sdk/bin/amxmlc" -debug=true -theme="$sdk/frameworks/themes/Halo/halo.swc" -target-player=32.0 -swf-version=43 \
    -source-path+="$ROOT/multiplayer" -source-path+="$ROOT/multiplayer/match" \
    -output "$out/GazOnline.swf" "$src"

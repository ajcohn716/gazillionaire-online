# Local tests

With JDK 17 on PATH, FFDEC_JAR and game data set as in [Build](BUILD.md),
run the following in order. Never run two source preparations concurrently.

```bash
tools/bootstrap.sh --reuse-assets
python3 -m unittest discover -s tools/code_match
tools/verify.sh
env -u WAYLAND_DISPLAY WINEPREFIX="$PWD/build/wine-tests" xvfb-run -a tools/verify_runtime.sh
tools/build.sh online
python3 tools/action_inventory.py
tests/market.sh
```

The two Wine runners disable audio drivers in their own processes.
Use dedicated prefixes. The runtime comparator stops its prefix's wineserver.
The normalized comparator prints results even on certain differences. Inspect
its counts and use bootstrap as the strict gate.

The market runner creates a temporary driver from the upstream fixture setup,
waits for Flex initialization, checks baseline serialized hashes on local
buy/sell, then drives two Python TCP peers against the live AIR SWF. A second AIR
process authenticates with one slot, buys, replays the buy and sells through
GameTransport and TcpTransport. The harness requires its success marker.
It checks slot privacy, authentication, bad lengths and versions, malformed
commands, turn order, resources, stale and replayed actions, reconnect and
the final serialized hash. It does not complete a match or test a remote UI.
The two-client smoke uses synthetic initialization and real game handlers.
Keep credentials, test logs and all screenshots under ignored build storage.

To opt into the separate single-account Steam sidecar experiment, follow
[the probe setup](steamworks-feasibility.md#experimental-linux-transport).
Default tests never call Steam. The AIR peer is a scripted client with no
rendered UI. Private test files are written inside a temporary build directory.

After the AIR peer exits, the runner buys again and shuts down the authority.
It leaves an incomplete pending file and launches a fresh AIR process, verifies
the credentials, cash and cargo, retries the previous ID and sells back to the
baseline state. A third launch must reject a one-bit payload change before
listening. This is orderly restart coverage for a quick-trade boundary only.

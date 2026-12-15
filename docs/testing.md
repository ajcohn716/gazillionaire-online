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

## Full turn characterization

Run `tests/match.sh` after the online build. Host loads the actual Flex
application from the mod SWF in a separate domain on the AIR display list.
It runs the original Novice initialization, two human slots and six AI
opponents. Both scripted seats use only their projected view. The policy
chooses ships, trades using supply and price information, collects fares,
pays wages and debt, buys fuel, declines event offers and passes on bids.
It chooses to stop on the original victory screen. A bankruptcy alone is
insufficient for a passing match.

The seeded stream replaces the three Math.random draws only when explicitly
installed by the fixture. The game still computes every range, event and
AI choice. No scores, cash, targets, turn order or winner are preloaded.
Inspect the step trace in ignored storage. Columns are revision, post-action
week, acting slot, prior screen, action, argument, resulting screen, cumulative
AI turns, draw count and first winner. These are private server diagnostics.

Run `tests/match.sh network` for two scripted AIR clients and a third AIR
process hosting the actual game. It challenges an inactive slot, disconnects,
authenticates both clients and pauses at the first week-three PlayerTurn.
All three processes exit. A fresh host replays 79 commands and verifies every
serialized-state fingerprint. New clients reconnect with the same credentials
and challenge duplicate IDs. Both must report the same final revision, owner,
round and winner. The SHA-256 of LF-normalized step lines must equal the
uninterrupted seed-1234 trace (ed542c56e2f363b83d4257a5a82ba485366caa2f62594aab0a6553f8a13b48fb).
This compares network and local mod behavior. Original versus rebuilt
bytecode and runtime fixtures remain separate gates.

Run `tests/compare-actions.sh` for the 301-command original-versus-online
comparison using the actual purchased SWF in the original leg. Checkpoints
assert planet replacement, upper preset, balance changes and restored quantities. The original
leg uses its own RNG, so the comparison excludes the test draw counter and
does not compare whole saves. Then regenerate the [inventory](action-coverage.md).

Run `tests/client.sh` for two muted Flex applications on a virtual display.
A test-only script creates and joins a lobby, disconnects the ready guest,
reclaims the slot, readies again and exercises ship selection and the first
handoff via button events. The normal client build omits the script.
Run `tests/match.sh views` to resolve the full fixture against the server's
presented controls, including generic Flex button operations. This local
test checks that the inactive seat gets no screen and travel choices have
text. It does not click through a whole match in separate windows.

Run `tests/client.sh full` for the full seed-1234 match in two Flex windows.
This compiles a separate test client with scripted button dispatch, a faster
waiting poll and the deterministic seed. Each seat uses only its received
view and the list of controls presented to it. The driver fills numeric inputs
and dispatches click events. Both seats must reach Game over at revision 3237,
week 91 with winner 12. The transition checker compares every revision, week,
seat, phase before and after, AI count, RNG count and first winner against the
TCP fixture. Button IDs differ from direct intents and are excluded. This
check does not compare each saved byte or test manual mouse positioning.

### Normal launcher regression

Run `tests/client-lobby.sh` after building Online.swf. This uses xdotool
and xclip inside the muted Xvfb session. It launches the regular client
through tools/play-online.sh, clicks Create lobby and Copy, then verifies
the guest can authenticate and ready over loopback. The invitation stays
on the disposable display. This test is separate from the scripted client
build because different Flex source roots previously hid a startup failure.

`tests/client.sh resume` opens two windows, plays through both ship choices,
closes the listen session, selects the latest journal and requires the
original seat credentials and revision 10 after rejoining. The separate
network fixture disconnects each TCP player at their first Choice and
compares the full projected view on reconnection before submitting once.
The dedicated harness rejects bad lengths, wrong versions, bad tokens,
nonprintable bytes, premature starts, stale and out-of-turn requests.
It verifies custom names replay through the original company dialog.

Run `tests/match.sh positive >build/positive.log 2>&1` for the first twelve
affirmative event decisions and small positive bids. Run `tests/match.sh
extend >build/extend.log 2>&1` for continuing after victory and checking
the new goal. Both use the actual projected controls. Regenerate the
inventory to include successful logs. Counts include shared prefixes.
The dedicated test repeats setup with six TCP seats and restores the same
private market view, even when the restart defaults request two seats.


## Private alpha evidence

After the baseline and online builds, run the following sequentially from
the checkout. Keep the scripts' virtual displays and isolated audio settings.

```sh
tests/match.sh network
tests/compare-actions.sh
tests/match.sh positive >build/positive.log 2>&1
tests/match.sh extend >build/extend.log 2>&1
tests/match.sh decisions >build/decisions.log 2>&1
tests/match.sh rare >build/rare.log 2>&1
python3 tools/action_coverage.py --require-evidence
tools/build-server.sh
python3 tests/dedicated.py
tests/client-lobby.sh
tests/client.sh resume
tests/client.sh full
tests/source-kit.sh
```

The evidence check needs the successful logs from this checkout. Run in
a fresh build tree to avoid stale evidence. The decisions run takes the
other path at the week 69 debt prompt. The rare fixture injects a holding,
a stock crash flag and later a human winner at the maximum target. These
changes occur only in the disposable test driver. The dedicated runs
pair each supported level with its matching seat count. This covers each
setting individually, without testing the entire Cartesian product.

`python3 tests/installer.py` additionally needs an existing local SDK and
the purchased game in its default Linux Steam folder. Set GAZ_TEST_SDK
to the authorized SDK 1.65 zip to build the helper in the disposable kit.
The installer test checks credential separation in the tunnel arguments,
staging for Windows and strict reconstruction. It does not download the
cold SDK, initialize Steam, contact a remote SSH host or run Windows.

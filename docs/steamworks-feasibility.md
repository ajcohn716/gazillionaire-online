# Steamworks feasibility for 1169100

## Local evidence (2026-12-15)

Steam build 4594973 ships a PE32+ x86-64 Gazillionaire.exe. Its import
table contains KERNEL32, SHELL32, USER32 and SHLWAPI. Searching the complete
install found no steam_api.dll, steam_api64.dll or FRESteamWorks.dll.
META-INF/AIR/application.xml declares com.amanitadesign.steam.FRESteamWorks.
The ANE descriptor says 0.7.0 and lists Windows-x86, MacOS-x86-64 and
default. Only the default payload is installed. The ActionScript wrapper
calls AIRSteam_Init and starts a 100 ms callback timer on success. The
extracted application has no FRESteamWorks, SteamAPI or ExtensionContext
references. No native interface version or successful initialization could
be established. 0.7.0 is the extension version.

A GE-Proton11-2 prefix exists. AIR 32 ADL ran under Wine 11.23.
Neither finding establishes that Steam callbacks, overlay invites, lobby
joins or native networking work through Proton. Test a Windows x64 helper
inside the intended Steam launch environment separately from a Linux helper.

## Probe

Valve's [SDK package](https://partner.steamgames.com/doc/sdk) supplies the
headers and link library. The first configure failed because no SDK was installed. With the user-supplied
1.65 SDK (archive SHA-256
8c42792e09100988e31e3dc069de2eb1bc60702a0445bb37298ba0c54067c202),
CMake and GNU C++ 16.2.1 built the Linux x86-64 probe. SDK interfaces
are SteamMatchMaking009, SteamNetworkingSockets013 and SteamNetworkingUtils004.
These versions refer only to the probe.

| Test | Observed under the Linux Steam client |
|---|---|
| 1–3 Init, local SteamID, license | Passed. Logged in, subscribed, app owner equals current user, no family loan or free weekend |
| 4 Create | Friends-only lobby created and left. No invitations sent |
| 5 Discovery and join | Pending second owner |
| 6–8 Sockets, CreateListenSocketP2P, ConnectP2P | Valid handles and connected callbacks on both ends of a same-account self-connection |
| 9 Reliable exchange | Query, response and acknowledgment received locally |
| 10 Relay | Status 100, 25 valid relays, 2 great. Self-connection reported relay POP 0 |
| 11 Separate networks | Pending second owner and separate network |

The self test uses the real lobby and P2P API, with both endpoints in
one process. It does not test remote authentication, NAT traversal, invitation
launch, discovery, public listing, relay routing, a second owner or Proton.
No public lobby was opened. No AppID-specific denial was observed.

With authorized developer access, configure using
`cmake -S probes/steam -B build/steam -DSDK=/absolute/path/to/sdk`
and `cmake --build build/steam`. Run each helper from an authorized Steam
context for 1169100. For local development only, run from build/steam with steam_appid.txt
containing 1169100, as in this test. Never package that file. Run
`./gaz_probe status` for relay readiness and `./gaz_probe self` for
a transient friends-only lobby and local exchange.
Run `gaz_probe status` on each machine. Check [initialization prerequisites](https://partner.steamgames.com/doc/sdk/api)
and verify the account holds its own license. A subscription check alone
does not authenticate a remote peer. Keep IDs and logs private.

Use `gaz_probe host GUEST_ID` for a friends-only lobby. The host requests
the invite overlay. Test `gaz_probe join HOST_ID LOBBY_ID` on the guest.
This explicit join does not prove launch via an invitation. For a separately
authorized public test use `gaz_probe public GUEST_ID` and
`gaz_probe discover HOST_ID`. Compare both logs, repeat on different ISPs
without forwarded ports, and record the actual connection relay POP.
[Discovery](https://partner.steamgames.com/doc/api/ISteamMatchmaking),
[P2P sockets](https://partner.steamgames.com/doc/api/ISteamNetworkingSockets)
and [relay service](https://partner.steamgames.com/doc/features/multiplayer/steamdatagramrelay)
need separate evidence. Readiness alone cannot prove a relayed session.

## Decision

Prefer a transport-only sidecar. A new x64 ANE would avoid IPC but require
AIR packaging and native crash handling inside the game. A sidecar can
pump callbacks independently and use inherited private pipes with bounded
frames. Bind authenticated Steam identities to server slots. Never expose
game mutations or arbitrary invocation over IPC. Steam launch options and
depot publication under the original AppID require the publisher or a partner
granted the relevant app management rights. No evidence yet shows a
publisher-only switch blocking ordinary client P2P. Confirm intended use
with LavaMind before distribution. Gate release of SteamTransport on a successful two-owner test. Keep direct TCP independent and restrict Internet testing to a private
VPN or authenticated encrypted tunnel.

## Experimental Linux transport

The optional SteamTransport implements GameTransport for a separately
launched local helper. The helper forwards one bounded length-prefixed
frame per reliable Steam message. Its local connections bind to loopback.
The AIR server still authenticates the invitation and owns every mutation.
Neither AIR nor the TCP server loads a Steam library. The Linux experiment
uses temporary TCP ports for Wine interoperability. Use private pipes or
authenticate IPC before use on shared machines. The first local connector
can occupy the test socket. Never use the experiment for sensitive sessions.

After configuring the SDK and development AppID above and building online,
run `GAZ_STEAM_TEST=1 tests/market.sh` with Steam running and a licensed
owner signed in. This explicitly opts in to a temporary friends-only lobby.
The runner starts the Linux C++ helper with bridge-self, reads its loopback
port from stdout and launches an independent AIR client in Wine. It requires
matching counts on both Steam endpoints and the same final game save hash
as the direct test. The 2026-12-15 run passed four requests and four
responses (authenticate, buy, replay, sell) through real Steam sockets
on one account. The helper closed the listener and left the lobby.

The experimental two-owner modes are `bridge-host GUEST_ID AIR_PORT`
and `bridge-join HOST_ID LOBBY_ID`. They have not been tested.
The helper accepts only the expected lobby member, and carries no Steam
identity in the game protocol. Production needs an authenticated binding
between that identity and the assigned slot. Test time limits apply.
The original experiment did not cover Windows or relayed remote traffic.

## Match and guided remote check

`GAZ_STEAM_TEST=1 tests/match.sh network` starts a temporary friends-only
self-connection for seat 1 and direct TCP for seat 0. The 2026-12-15
Linux run forwarded 62 request/reply pairs before restart and 2,323 afterward,
including polling. Both peers reached revision 3,237 and matched the local
step trace. This is still a single-account test. The 600-second bridge
timeout allows a complete scripted match. The game authority has no Steam
dependency.

The [two-owner guide](steam-test.md) and a platform launcher are copied
beside the probe during build. A developer must supply each machine with
an authorized local test setup. Use SDK 1.65 and an x64 build. The Linux
guide status path passed. The original guide test did not cover invitations. The invite mode listens for GameLobbyJoinRequested_t from the
expected friend and verifies the joined lobby's owner and probe tag.
Route logging checks connected-state flags and the relay POP again on
message delivery. No Steam invitations were sent during local testing.

## Private alpha test path

The [launcher test](steam-test.md) builds a Linux helper from a local
hash-checked SDK archive. Its friends-only invitation, lobby search and
explicit join modes also accept framed game traffic. The guest uses the
local bridge port in its AIR invitation. The host connects to AIR only
after the first validly framed remote message, so copying the invitation
does not consume the five-second authentication window. Connected route
and POP are sampled at the first received frame and every 100 thereafter.
The human session timeout is twelve hours. The self-test now waits eight
seconds before the first join. It remains a single-account experiment.

The normal AIR lobby passed under the standalone Steam-installed Proton
10 runtime on Arch. That run had no Steam overlay or publisher launch
integration. Linux self-traffic, a readiness code and an initialized
client cannot establish cross-network or SDR compatibility.

## Private Windows and Linux invitation path

The **steam.2** host can choose a friend in AIR. The host launcher starts
a loopback control socket with a random launch token. After authentication
the socket accepts bounded friend-list, invite and stop requests. Only
IDs returned by the local helper can be invited. AIR supplies the selected
guest seat directly and the local controller writes its credentials to the
helper's stdin. The helper creates a private two-member lobby and requests
a direct invitation. The guest accepts in Steam with the helper already waiting.
Check the invitation sender, lobby owner, mode tag, lobby membership and
authenticated P2P identity. A one-use local nonce lets the new guest AIR
window join automatically. The host substitutes the selected seat's original
session and key only on loopback. The guest cannot select another seat.
Existing AIR validation and serial simulation still apply.

Build from the repository on Linux using an authorized Valve 1.65 SDK,
Mono mcs, CMake and LLVM-MinGW. Use the runtime flag only with permission
to include the win64 redistributable for this private playtest.

```sh
python3 tools/package_windows.py --steam build/valve/sdk --private-runtime \
  --compiler build/llvm-mingw/bin/x86_64-w64-mingw32-clang++
tests/steam-setup.sh build/releases/*steam.3-setup.exe
tests/invite-listener.sh
tests/lobby-invite.sh
```

The wizard embeds the x64 helper, pinned Valve runtime, LLVM license and
project source payload. The user enables the local Gazillionaire 1169100
test context on first Steam use. Neither the SDK archive nor a development
AppID file is shipped. Keep this package private. The default installer
still builds without Steamworks.

For a developer self-test use `GAZ_STEAM_TEST=1 GAZ_SEAT_TEST=1 tests/match.sh network`.
To test the Windows helper set GAZ_SEAT_PROTON to a standalone Proton 10
executable and prepare the same authorized local context in build/steam-win.
The test uses an isolated Proton prefix and disposable AIR players. A local
route is expected. A real two-owner cross-network invitation, native Windows
and remote relay transport need separate testing.

### Automatic Windows guest

The **steam.3** launcher starts the optional listener after setup or on
reopen. While idle it waits for the Steam join request callback. A lobby
notification alone cannot start the game. The sender must be a current
Steam friend and the owner of the accepted lobby. Verify the lobby tag,
identity and ownership again before exposing a local guest connection.
The idle listener has no three-minute cutoff. Connection setup after the
click and the host invitation still have three-minute deadlines. Pause
or close the launcher to stop listening. No startup task, service or
retail launch override is installed.

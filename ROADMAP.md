# Gazillionaire Online progress

2026-12-15, upstream 7667c9f. See the latest release entry below.

* **0 — Reconstruction verified.** Portable FFDec flashlib changed casts.
  Isolated export restored checksums. Nine tests, 9,120 scoped bodies,
  666,482 bytes and 4,822 normalized methods passed. 36 whole-class
  differences remain as upstream. AIR fixtures matched under Wine.
  Virtual-display checks reached the first single-player turn and a Week 1
  two-human market purchase and sale. No complete offline match yet.
* **Steam feasibility partial.** SDK 1.65, ownership, friends-only lobby,
  relay readiness and reliable self-P2P passed. Experimental Linux sidecar
  carried a full scripted match on the same account. Need another owner on another
  network for discovery, invites, remote exchange and relay verification.
  [Details](docs/steamworks-feasibility.md).
* **1 — Characterization in progress.** Candidate scan and screen review
  started. Complete alias, timer, event and intermediate save tracing.
* **2–3 — One full scripted path verified.** Two independent AIR clients,
  original simulation, six AI opponents, interactive events and normal exit.
  [Coverage](docs/action-coverage.md) lists missing operations and tests.
* **4 — [Flex UI](docs/play-online.md) in progress.** Two windows exercised
  a private lobby, reconnect, readiness, ship selection and turn handoff.
  Both windows went on to Game over at week 91. The 3,237 scripted
  button events matched the TCP transition trace. A separate local view
  run passed after planet selection and amount presets were added.
  Human full-match and native Windows tests remain open.
* **5 — Recovery in progress.** Market checkpoints and deterministic
  full-match replay passed orderly restart. Listen saves now use recorded draws.
* **6–7 — Local [source kit](docs/online-kit.md).** Verify the archive with
  `tests/source-kit.sh`. Cross-network transport, migration, clean-machine
  installation and uninstall trials are pending.

## Full turn driver

Two in-process runs with fixture seed 1234 reached the original Novice
5 million victory and exit through WinGame3. Identical traces across 3,237
accepted actions, 91 weeks, 546 AI turns, 307 trades and 77 interactive
decisions. Player 2 went bankrupt in week 69. AI slot 12 won. The initial
Master strategy spent no money because players started without cash and
failed on bankruptcy. Added the actual bankruptcy handlers and a trading
strategy using visible prices and supply. See docs/testing.md.

## Independent AIR sessions

The v2 loopback run completed the same 3,237-action match with two scripted
AIR players and one authoritative game. Both agreed on revision 79 before
an orderly restart and on revision 3,237, week 91, winner 12 after reconnect.
The initial high-rate client disconnected at step 1,793. Pacing each action
fixed the test without removing socket limits. The prior market suite passed
after sharing the session listener. Whole-match crash recovery, human playtesting and
additional seeds remain separate checks.

The mixed single-account test also passed the full local trace. The Steam
helper forwarded 62 pairs before restart and 2,323 afterward. A guided
launcher and route diagnostics are available for the pending two-owner test.

The [binding inventory](docs/action-coverage.md) accounts for all 519 clicks.
337 have a mapped operation, including equivalents. A 301-command fixture
matched the purchased and mod SWFs for planet replacement, amount preset, finance, non-quick trading, warehouse
transfers, supply target and ticket price. Remaining branches are listed in
the inventory. Original file and account operations stay local.

## Private dedicated host

[Linux launcher and systemd example](docs/deployment.md) use Wine and Xvfb.
An isolated Novice run restored both credentials and the same private market
screen at revision 15 after randomizing planets and choosing both ships.
Duplicate IDs and altered or incomplete journals were rejected. The server
records actual random results. The systemd unit was checked locally with
its install path substituted. Debian, LXC, power-loss handling, migration
and long dedicated matches remain unverified.

## Host startup regression

The dev.1 normal build compiled the MXML as ui::GazOnline. Its package
could not resolve the loaded game's internal currentStrings field and Create
lobby failed with #1069. The scripted build staged the source outside ui
and missed this. Both builds now stage the same default-package entry point.
The host also restores the lobby window after the loaded game applies its own
fullscreen settings. See [normal launcher regression](docs/testing.md).
The normal launcher passed creation, invitation copy, guest authentication
and readiness on the private display. The scripted two-client check passed
reconnection, ship selection and the first turn after the change.

## Alpha audit

[All 519 click bindings](docs/action-coverage.md) classified. Added all
13 shortcut toggles, Toggle all, the chart origin, option navigation,
confirmation dismissal and keep-playing dispatch. Guarded host-only dialog
focus and keyboard callbacks. The 301-command differential path includes
stock transactions, insurance, advertising, shortcut reversibility,
tax notice and reports. The 3,237-step presented-control trace still
matches the fixture. Branch and manual testing remain open.

## Persistent alpha lobby

Selectable 2–6 human seats, the original six opponents, private codes,
company names, amount range, host journals, resume, diagnostics and save
and exit are implemented. Two Flex seats resumed revision 10 at PlayerTurn.
The normal launcher accepted a guest under Wine and Proton 10 on Arch.
Both TCP seats reclaimed pending events at revisions 174 and 284 and
matched the original 3,237-step fixture. Dedicated replay, bad frames,
private views and the original-vs-baseline AIR fixtures passed. More than
two human participants and full manual play still need field testing.

## Branch and hosting checks

Original affirmative event callbacks ran 12 times with four one-unit
auction bids. A separate run continued after the first victory and raised
the target to 10 million at week 92. Six scripted human slots chose ships,
entered the market and resumed the private page at revision 31 on the
dedicated server. These tests do not establish all event outcomes.

## Steam handoff

The optional Linux helper now waits for a framed guest message before
connecting to the AIR host. The five-second unauthenticated lifetime had
previously started while the guest was still copying the invitation.
A single-account bridge with an eight-second join delay completed 3,237
actions with restart at 79. Remote invites, lobby discovery, joining,
reconnection, route and full gameplay still require two licensed owners
on separate networks. No public listing or external deployment.

## Alpha regression evidence

301-command retail comparison, all ship previews, grid selections,
filtered supply views, credit limits, reports, ads and planet indices.
210 authoritative rows have command equivalents. Ten are setup actions
and one is automatic fast travel. All five levels and all five player
counts passed dedicated start and restart in paired configurations.
The debt cancellation, retry, yes and Special path passed at week 69.
Synthetic stock crash and terminal human victory fixtures passed. The
host reports the first winner and handles a match with no winner.
This establishes handler coverage. Event distributions, all planet
specials, a winning auction, timing interleavings and manual play remain
open. See [evidence and limits](docs/action-coverage.md).

## 0.1.0-alpha.1 private candidate

Use [Play Online](docs/alpha-qa.md) for the graphical Linux installer,
host, guest, SSH tunnel and optional two-owner Steam trial. Tested installer
backend with the purchased copy, existing Flex/AIR SDK and supplied Valve
archive. Verified Tk startup, local SSH forwarding using temporary keys,
a normal lobby with standalone Valve Proton 10 on Arch and two scripted
Flex windows through week 91. Linux staging produced link-free Windows
runtime files. This local source kit contains no such runtime files.

**Manual acceptance is pending.** Need a clean machine to test prerequisite
setup and cold SDK download, two people to complete a game, and two licensed
Steam owners on separate networks for invitations, discovery, live P2P,
relay evidence and reconnect in both hosting directions. Windows native
execution, Steam-managed launch, Debian systemd and unprivileged Proxmox
LXC remain unverified. No push, publication or deployment.

## Windows client build · 2026-12-15

The Windows Python driver runs the independent baseline and all strict
checks before generating the multiplayer overlay and compiling the client.
The Linux bootstrap passed with reused assets. Windows embedded Python
3.14.3 and Temurin 17.0.18 under isolated Wine built twice from the
purchased installation, including a path with spaces. Both builds matched
9,120 scoped bodies and 666,482 code bytes. A muted virtual-display test
of the resulting client created a local lobby and a TCP guest joined and
readied. Native Windows and remote human play remain open.

## Windows setup wizard · 2026-12-15

Compiled an unsigned x64 WinForms EXE with an embedded project source
archive and separate SHA-256. Under Mono the UI opened on a virtual
display, tunnel input checks passed, and the wizard downloader fetched,
hash-checked and extracted all five vendor ZIPs from a cold cache. Also
tested cached extraction. The isolated Wine builds above used the Windows
toolchain, including one run from the wizard's extracted payload.
Still need native Windows end-to-end setup, Steam library detection,
launcher persistence, Windows OpenSSH forwarding, firewall and DPI checks,
and a two-owner remote match. No public release.

## Steam seat transport · 2026-12-15

Ported the game bridge to Winsock. The new private invite path binds one
selected Steam friend to a copied guest seat. The reusable session and
seat key stay with the host. Both localhost connections use bounded frames.
The guest auto-launches with a one-use local nonce. The original AIR
authority still validates every move.

Linux and Windows (Wine) loopback tests passed fragmented input, credential
substitution, replies, ready, duplicate hello and oversize rejection.
The initial Windows helper failed during Steam ID lookup under Proton.
Switching Steam ID returns to the SDK flat API fixed it. With the existing
licensed app context, Proton 10 ran the Windows x64 helper through a self
lobby, reliable exchange and the scripted two-client game on a muted
virtual display. Both Linux and Windows helper runs matched 3,237 actions
to week 91 with restart at 79. Windows carried 61 request/reply pairs
before restart and 2,325 after. One Steam account, local route only.
The two-owner callback, remote transport and relay use remain unverified.

## Private Steam invitation wizard · 2026-12-15

The separate unsigned steam.1 installer embeds the tested Windows helper
and the authorized, hash-pinned 1.65 win64 redistributable for this private
test. The SDK, development context, generated game and purchased data are
excluded. Verified the package checksum, embedded payload and runtime,
negative runtime and friend parsing tests, Mono UI startup, Linux launcher
friend selection and Windows friend enumeration under Proton. The Windows
tools rebuilt the embedded client under Wine. The normal guest auto-joined
a local fixture and polled. The ordinary TCP lobby still accepted and
readied a guest. No invitations were sent.

Before broader use, verify installation on native Windows, actual invitation
acceptance between two owners on separate networks, automatic guest launch,
gameplay, reconnect, role reversal and the observed route. Both launchers
must be running for invitations. One guest per Steam session. Cold launch
and publisher depot integration remain out of scope for this private build.

## In-game Steam invitations · 2026-12-15

Added the host friend picker, open-seat check, direct invitation and
pending cancellation in the AIR lobby. The steam.2 Windows installer and
Linux launcher use a per-launch authenticated loopback channel. No guest
credential goes through the clipboard for this path. The guest protocol
is unchanged. The steam.1 guest can still wait in the launcher.

The real Steam friends list loaded from the normal Linux launcher command
and from the Windows build under isolated Proton 10. A separate muted
virtual-display test used fictional friends and a substitute helper to
select one friend, authenticate an actual local AIR guest in Seat 2 and
ready it. The ordinary TCP lobby and both clients' save/resume at revision
10 passed. The updated Windows payload rebuilt from the purchased copy
under Wine with strict verification. No real invitation was sent. Native
Windows and actual cross-account invitation, acceptance and remote play
still need the two-owner test.

## Automatic Windows invites · 2026-12-15

The private steam.3 wizard listens after one-time opt-in and on subsequent
launches, including while minimized. Guests accept in Steam without
selecting a host. The callback pins the friend and lobby. The helper checks
the lobby owner, protocol tag, friendship and remote identity before the
launcher opens AIR. Pause or close the launcher to stop listening.

The Windows helper under isolated, muted Proton 10 checked ownership and
stayed ready for 185 seconds without joining. The isolated Mono launcher
test used simulated helper messages to exercise pause, early port rejection,
a single guest launch on acceptance, rearming and shutdown. Identity and
loopback tests passed. Verified the installer checksum, embedded helper
and runtime, and unchanged steam.2 game payload. No invitations were sent.
Native Windows and actual two-account acceptance over separate networks
remain open. A closed launcher cannot receive callbacks for this private
build. The Linux guest flow still requires manual waiting.

## Windows release automation · 2026-12-15

Rebuilt the steam.3 installer locally with the same SHA-256. Both CI paths
passed from a clean source copy without the SDK or game. Coverage includes
nine Python tests, source packaging, wizard and runtime checks, loopback,
a comparison of the embedded kit with the checkout and simulated invitations
under Xvfb. A simulated GitHub API rejected a public destination, a different
commit and altered installer bytes. Hosted Actions, actual draft publication
and a tester download remain unverified pending a private destination.
Native Windows and remote two-account play remain open.

## Public Windows playtest candidate · 2026-12-15

Enabled public prereleases on ajcohn716/gazillionaire-online with an
explicit publishing flag. The unofficial steam.3 installer passed local
CI including the simulated invite and draft tests. No game, SDK archive,
headers or import libraries are included. The Steam option uses the
purchased game's AppID after opt-in and retains the ownership checks.
Publisher endorsement is unconfirmed. Hosted verification, native Windows
and two-account remote play remain to be checked.

## Public Windows prerelease · 2026-12-15

Published [steam.3](https://github.com/ajcohn716/gazillionaire-online/releases/tag/v0.1.0-alpha.1-steam.3)
from 08239ea. Push CI passed. Retried a slow Ubuntu dependency download on
a fresh runner. [Test and publish jobs](https://github.com/ajcohn716/gazillionaire-online/actions/runs/49659416496)
passed. Anonymous downloads of the EXE and checksum matched the local files
byte for byte. Installer SHA-256 is
`0ea16f2f59d3a3025215bcae7ba2a086b7ae320dc06a7c337b04d34630eca9a6`.
The installer is unsigned. Native Windows and a live invite between two
owners on different networks remain unverified.

## Windows invitation compatibility · 2026-12-16

Confirmed the steam.3 installer references String.Split(char, StringSplitOptions)
in the async invite reader, matching the Windows missing-method report.
The steam.4 launcher uses the existing route match and compiles against
Framework 4.6.2 reference assemblies for compatibility with Framework 4.8.
The new binary has no String.Split reference. The verified kit matches
steam.3 byte for byte and the launcher reuses its installation. Local CI
passed including route parsing, simulated upgrade, pause, re-enable, guest
launch and rearm. Added a desktop .NET Framework check on the draft EXE.
Actual Windows Steam callbacks and remote play remain unverified.

## Encrypted direct TCP · 2026-12-16

Host direct opens an explicit IPv4 TLS 1.3 listener (TCP 27650 by default).
The authenticated local lobby gives each guest a separate random key.
Join direct checks that key during the handshake and launches AIR. The
existing loopback server still authenticates each seat on the serial
authority. The direct installer contains no Steam SDK or helper.

Built the normal Linux client and ran the Windows wizard payload with
verified cached downloads under isolated Wine. Its independent bytecode
check passed. Two network namespaces joined by a veth pair carried the
real lobby invitation from Linux to the Windows guest. In separate muted
Wine prefixes and Xvfb displays, both seats readied and the host started
Week 1. Host reached Planets, guest saw Waiting for your turn. Repeated
with tests/direct-network.sh. Loopback tests cover wrong and expired keys,
bad frames and reconnects. A native Windows game, a residential WAN with
port forwarding, and a complete human match remain unverified.

## Direct TCP release verification · 2026-12-16

Published [direct.1](https://github.com/ajcohn716/gazillionaire-online/releases/tag/v0.1.0-alpha.1-direct.1)
from 0bdb77c. [CI](https://github.com/ajcohn716/gazillionaire-online/actions/runs/49972331823)
passed the Python transport tests on Windows Server 2022 and Ubuntu 24.04,
compiled and checked the Windows launcher on desktop .NET, and packaged
both downloads. Anonymous downloads matched both SHA-256 files and local
builds. Compared all 36 Windows embedded inputs and 167 Linux files.
Exercised the published Host direct and Join direct controls against a
fixture helper under Mono on Xvfb. The previous local lobby and simulated
Steam invitation tests passed too. No router or firewall changes were made.
The real game test used Wine, not native Windows or a residential WAN.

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
headers and link library. No steam_api.h was found locally and the download
page requires Steamworks access. CMake detected GNU 16.2.1 and stopped at
the SDK precondition. The C++ source is uncompiled. No second owner on
a separate network is available. No service call was attempted.

| Test | Status |
|---|---|
| 1–3 Init, local SteamID, current subscription | Blocked by SDK. Verify both owners independently |
| 4–5 Create, discover, join, invite | Untested, requires a second owner for joining |
| 6–8 Sockets availability, listen, connect | Untested |
| 9 Reliable request, response and acknowledgment | Untested |
| 10 Relay readiness and selected route | Untested |
| 11 Separate networks without forwarded ports | Blocked by second owner/network |

With authorized developer access, configure using
`cmake -S probes/steam -B build/steam -DSDK=/absolute/path/to/sdk`
and `cmake --build build/steam`. Run each helper from an authorized Steam
context for 1169100. The probe supplies no AppID override.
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
with LavaMind before distribution. Defer SteamTransport until both peers
pass. Keep direct TCP independent and restrict Internet testing to a private
VPN or authenticated encrypted tunnel.

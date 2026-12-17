# Two-owner Steam connection test

Use two friends, each signed in to their own licensed copy of Gazillionaire
on different networks. No router changes, VPN or port forwarding for this
test. Leave the original game closed. Never exchange passwords, access codes or saves.

## Private Steam invitation

Open **Play Online** on Linux or the **steam.4** wizard on Windows.
A Linux or **steam.2** host can invite a **steam.4** guest.
This test supports one Steam guest at a time.

1. On Windows choose **Install and verify** once. Enable the optional
   Gazillionaire test context when prompted. The authorized runtime is
   bundled. On Linux, if needed, prepare the helper once with **Set up
   Steam helper** and your authorized SDK. Reopen the updated client.
2. The Windows guest signs in to Steam, opens **steam.4** and leaves
   **Play** alone. After the one-time Steam opt-in, the launcher shows
   **Ready for Steam invites** automatically. It can be minimized. Steam
   may show Gazillionaire as running. **Pause invites** stops listening
   until **Enable invites** or the next launch. To limit invitations to
   one friend, pause and use **Steam friends** and **Wait for selected**.
   Linux guests still use **Load Steam friends** and **Wait for selected
   friend**. Older Windows guests use **Wait for invite**.
3. The host chooses **Play** and **Create lobby**. Keep the default
   **Seat 2** for a two-player game. In the lobby click **Steam friends**,
   choose the intended friend and click **Invite**. Check the SteamID if
   there are duplicate names. Only an open seat can be invited. **Cancel
   invite** stops the pending connection. **Copy** is for manual TCP play.
4. The guest accepts in Steam within three minutes. The game should
   open in the lobby. Both choose **Ready**. The host chooses **Start game**.
   Neither player needs to exchange a seat code or configure a tunnel.
5. If disconnected in the lobby, close the guest game and keep the
   launcher open. Automatic listening resumes when the game closes.
   Repeat from step 2 once the seat opens (up to 30 seconds).
   If disconnected during play, the host can **Save and exit** and **Resume**
   to return to the lobby before inviting again.

If accepting launches retail Gazillionaire, close it normally and verify
the guest helper was waiting under the correct account before retrying.
Steam delivers [in-game invitation callbacks](https://partner.steamgames.com/doc/api/ISteamMatchmaking#InviteUserToLobby)
to a running application. Cold launch into this unofficial launcher is
unsupported. Record the OS, direction and last successful step. Stop on
a license or initialization error. Do not share local files or credentials.

## Optional Linux connectivity diagnostics

1. Follow the [local installer](alpha-qa.md) on each computer. Each tester
   also needs CMake, a C++17 compiler, their own authorized Steamworks
   SDK 1.65 archive and the Steam desktop client. Never send your SDK to
   another person. If access is unavailable, use private TCP.
2. Sign in and choose **Set up Steam helper**. Select steamworks_sdk_165.zip.
   This builds privately and creates the local Gazillionaire development
   context for 1169100. Choose **Status**. Stop on an initialization or
   ownership error. Exchange only the two displayed SteamIDs privately.
3. Leave **Carry game traffic** off. On the guest choose **Wait for invite**
   and enter the host's SteamID. On the host choose **Host** and enter the
   guest's ID. Select the intended friend if the overlay opens. Accept in
   Steam and look for the invitation callback, verified lobby owner and
   **Reliable exchange complete** on both sides within three minutes.
4. Repeat with a new host lobby and **Discover** after the lobby number
   appears. Friends-only lobbies may be absent. Try **Join by number** using
   the host's ID and lobby number separately. Log each route and failure
   independently. Do not open a public lobby. Reverse roles and repeat.

## Legacy Linux bridge with manual invitations

* On both computers open **Play**. The host creates a two-human AIR lobby
  and privately shares **only** the guest seat invitation. Treat it as a
  password. Both testers check **Carry game traffic** in Play Online.
* Repeat the entry method that worked. Enter the other owner's SteamID
  and, if requested, the lobby number. Both paste the original guest
  invitation into the masked prompt. The host helper uses the port.
  The guest launcher keeps the seat credentials locally for joining.
* When the guest sees **Steam connected**, choose **Copy join code**.
  Paste this replacement code in the AIR **Join game** field. Ready both,
  start and play through the [manual checklist](alpha-qa.md). Keep both
  helpers open. Use only trusted computers. A local process could occupy
  the single-use bridge. Each helper session has a twelve-hour limit.
* Record receivedFrames and route during actual gameplay on each side.
  Test a disconnect at a choice. Stop both helpers, return the guest to
  the menu and repeat the bridge steps with a fresh Steam lobby. Use the
  original guest invitation unless the AIR host resumed a save, in which
  case copy the current invitation again. Rejoin with the new bridge code.
  Check that the same decision is pending. Reconnection is manual.
* Finish the match, compare the end screen, stop both helpers, reverse
  roles and repeat. Record whether TCP still works independently after
  stopping both helpers. Neither remote gameplay nor SDR has been verified.

## Standalone short check without the launcher

1. Start Steam. Open the prepared test folder. On Windows double-click
   **Test-Steam.cmd**. On Linux run **./test-steam.sh** from that folder.
   The helper must be launched in the developer-provided 1169100 context.
   Stop if initialization or the ownership check fails.
2. Exchange only the two displayed SteamIDs privately. Decide who goes first.
   The guest types **invite**, presses Enter and pastes the host's number.
3. The host types **host** and pastes the guest's number. Note the lobby
   number. If Steam opens the invitation panel, select only the test friend.
   The guest accepts in Steam while both helpers are running. Record whether
   the helper actually reports receiving the invitation. If Steam opens the
   retail game instead, record that separately and close the game normally.
4. Both helpers should show a connected state and **Reliable exchange
   complete** within three minutes. Read the route printed during the exchange.
   Repeat with the players reversed.
5. For discovery, start another **host** test. The guest uses **discover**
   after the lobby number appears. If no lobby appears, repeat using **join**
   with the host ID and lobby number. A successful manual join does not pass
   the discovery or invitation checks. No public listing is required.

## Record each run

| Item | What to record |
|---|---|
| Pair | Windows to Windows, native Linux to Windows, or Proton to Windows |
| Direction | Which OS hosted and whether the two networks differed |
| Entry | Invite accepted, discovered, or manual join |
| Evidence | Connection states, route, POP, success on each end or error code |
| Network | Router unchanged, VPN off, wired, Wi-Fi or cellular |

**SDR** means the connected link had the relayed flag and a relay POP.
**relayed-unspecified** could also be another relay. **direct** indicates
no relay flag on the connected remote link. **local** cannot establish
Internet connectivity. Relay status 100 alone shows service readiness.
A cross-network success with unchanged routers demonstrates connectivity
for that pair. It cannot establish support for every NAT.

For a Proton check use a separately authorized Windows test build and
its developer-configured Steam launch context. Run the Windows helper
under Proton on the Linux side. Record the Proton version and whether the
overlay worked. A native Linux helper beside an AIR game running in Wine
does not count as this test. Never replace the purchased game's executable.

If the overlay is unavailable, record it and try manual joining. Code 1
means Steam initialization failed, 2 means the ownership or app context
check failed, 3 means a missing service, 4 means invalid input and 5
means a connection failure or timeout. Redact IDs and lobby numbers from
any shared screenshots. No upload is automatic.

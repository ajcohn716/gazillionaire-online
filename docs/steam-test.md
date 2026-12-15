# Two-owner Steam connection test

Use two friends, each signed in to their own licensed copy of Gazillionaire
on different networks. No router changes, VPN or port forwarding for this
test. Leave the original game closed. The helper tests connectivity only.
It does not start a match. Never exchange passwords, access codes or saves.

## Run the check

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

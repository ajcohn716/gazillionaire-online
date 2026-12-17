# Private playtest · 0.1.0-alpha.1

For **Host direct** and **Join direct**, use the [direct play guide](direct.md) instead of the legacy steps below.

The release gate is a complete game played by people. Automated matches
have finished. Human acceptance and remote Steam support are still open.
Keep the source kit and all test data private.

## Start here on Windows

For a [private Steam invitation](steam-test.md#private-steam-invitation),
use the **steam.4** installer to host from the lobby or listen automatically for invites on Windows.
The original alpha uses the TCP steps below.

1. Use 64-bit Windows 10 or 11 with .NET Framework 4.8, your own installed
   Steam copy and 4 GB of free space on your profile drive. Close the game.
   Keep the setup EXE in a private folder. It doubles as your launcher.
   This unsigned playtest requires a trusted copy. Check its SHA-256 against
   the organizer's separate checksum. Do not disable Windows protections.
2. Double-click **gazillionaire-online-0.1.0-alpha.1-setup.exe**.
   If detection misses your library, use **Browse** and select
   Gazillionaire.swf in the Steam game folder.
3. Choose **Install and verify**. The wizard downloads about 690 MiB of
   portable Python, Temurin JDK, FFDec, Flex and AIR from their distributors.
   Their own licenses apply. It verifies the archives, builds from your
   game and checks the original bytecode before creating the multiplayer
   client. No administrator account, Linux or WSL is needed.
4. Choose **Play**. For a local trial select **Second local window** too.
   Enable Diagnostics in both windows, create a two-player Novice lobby,
   copy Seat 2's invitation and use **Join game** in the second window.
   Ready both seats, then start from the first window.
5. For remote play the organizer must arrange a trusted SSH login, key
   and verified host key in advance. With Windows OpenSSH Client installed,
   enter user@host and the invitation's first number in the wizard. Choose
   **Connect tunnel**. Keep the wizard open. Paste the full invitation only
   into the game's join field. An existing [private tunnel](play-online.md)
   also works. Keep public firewall access disabled. Steam invitations use the separate experimental build.

For help, use **Save setup report**. This records the version, OS reported
by the runtime, setup stage and error type. Keep setup.log and local files
private. Retry after a failed download. Reopen the same EXE to play later.
Record Windows version, scaling, audio and resume results. To uninstall,
close both windows and the wizard, preserve any private saves, then remove
only the wizard EXE and its own %LOCALAPPDATA%\GazOnline folder.
AIR application storage is separate.

## Start here on Linux

1. Use your own installed copy of Gazillionaire on Steam. Close it.
   Compare the archive's SHA-256 in your checksum utility to the separately
   supplied checksum. Extract to a new writable folder in your home directory,
   outside Steam. Keep this folder for the duration of the match.
2. Have Python 3 with Tk, Java 17 JDK, Wine with Windows AIR support,
   Bash, curl, unzip, xdg-open and the complete FFDec 24.1.1 package
   installed. If something is missing, have the test organizer help with
   those prerequisites. Steamworks is optional.
3. Open **Play Online** using **Run as program** in the file manager. Allow
   execution under Properties if necessary. Choose **Install or rebuild**.
   If asked, select the folder containing Gazillionaire.swf and locate
   ffdec.jar inside the unpacked FFDec directory. Leave its lib folder
   beside it. Allow time for the SDK downloads and verification.
4. Wait for **Verified build complete**, then choose **Play**. In the game
   enable **Diagnostics** on both computers. Start with Novice and two
   players. Choose **Create lobby**. For a rehearsal on one computer open
   **Second window** from the launcher. For separate machines use the
   [private TCP instructions](play-online.md) or the [Steam trial](steam-test.md).
5. For TCP the host selects Seat 2 and presses **Copy**. Paste the entire
   private code into the guest window and choose **Join game**. Steam guests
   use the [automatic invite path](steam-test.md#private-steam-invitation). Each player selects **Ready**.
   The host selects **Start game**. Keep the hosting window open.
   Each player gets controls on their turn. Scroll the reports and buttons
   to see available actions. Press **Save and exit** on the host to pause.

## Manual sign-off

Record the version, OS, runtime, number of humans, difficulty, transport,
host, week, turn, last action, expected and observed result for each issue.
Mark each row passed, failed or untested. Do not count a skipped event as passed.

- [ ] Install from a clean extraction. Reopen the launcher and play without
      rebuilding. Check title art, all buttons, scrolling, window size and audio.
- [ ] Reject a damaged invitation and an occupied seat. Ready, unready,
      disconnect and rejoin. Verify the host cannot start early. Repeat
      with six humans and check the six additional computer opponents.
- [ ] Change a planet, cancel and confirm choices, name companies and
      pick different ships. Verify the current player and waiting screen.
- [ ] Buy and sell partial and full cargo. Check inventory, prices, cash
      and space. Try zero, oversized amounts and cancel. Exercise supply,
      warehouses, credit, repayments, bank, shares, payroll and fuel.
- [ ] Change fares, passenger pickup, advertising, insurance and shortcuts.
      Read charts and reports. Check special offers, tax, facilities,
      auction loss and win. Verify costs and toggles on the next visit.
- [ ] Alternate yes and no answers across journeys. Check debt restrictions,
      forced dialogs, turn handoff, AI actions, weekly interest and payroll.
      Confirm other seats cannot see private choices, cash or holdings.
- [ ] Disconnect while answering a choice, reconnect and answer once.
      Check for repeated charges. Save and exit mid-turn. Close the host
      app, reopen it, choose the timestamp and **Resume**. Reissue codes,
      ready everyone and compare the decision, week, balances and inventory.
- [ ] Finish without automation. Record the final result on both screens.
      Separately exercise bankruptcy and continuing after a victory.
      Repeat with the other person hosting. Log any screen without a way forward.
- [ ] End the session, stop any helpers and launch the untouched Steam game.
      Check ordinary solo and hot-seat turns using disposable saves.

For a problem, return to the menu after the host saves, press **Copy report**
and paste into a private text editor. Diagnostics record connection state,
revision, owner and week. Installation and launch failures also have local
build/install.log and build/launch.log. Review everything before sharing.
Remove usernames, paths, IDs, lobby numbers, invitation codes and private
game data. Never send a game folder, match log, SDK or Wine prefix.

## Environment runs for the organizer

| Environment | Evidence and remaining checks |
|---|---|
| Arch Linux + Wine | Local launcher lobby and scripted two-window game passed. Check fresh prerequisites, cold SDK downloads and manual play. |
| Arch Linux + Valve Proton 10 | Standalone Proton runtime passed the normal launcher lobby. Steam-managed launch and overlay are open. |
| Native Windows | Windows build and lobby tested under Wine. Wizard tested separately under Mono. Native AIR execution, display, persistence and firewall behavior need Windows. |
| Debian and unprivileged Proxmox LXC | Local Wine dedicated recovery tested. Both target systems still need [installation and restart checks](deployment.md). |
| Linux Steam helper | One-account self-test only. Two separate owners and networks required for all remote results. |

For Arch with the Steam-installed Proton runtime, from a verified checkout run
the following lobby regression. It uses isolated storage and a muted virtual
display. For a manual run set the same GAZ_PROTON for Play Online. Record
the exact runtime and repeat the checklist. For a Steam client launch trial,
add Play Online as a private non-Steam shortcut with the kit as working
directory. Leave compatibility handling to the script. This shortcut does
not validate publisher launch settings or invitation handling for 1169100.

```bash
GAZ_PROTON="$HOME/.local/share/Steam/steamapps/common/Proton 10.0/proton" tests/client-lobby.sh
```

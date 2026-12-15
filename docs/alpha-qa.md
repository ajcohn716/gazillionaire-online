# Private playtest · 0.1.0-alpha.1

The release gate is a complete game played by people. Automated matches
have finished. Human acceptance and remote Steam support are still open.
Keep the source kit and all test data private.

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
5. The host selects Seat 2 and presses **Copy**. Paste the entire private
   code into the guest window and choose **Join game**. For a Steam guest
   use the helper's replacement code. Each player selects **Ready**.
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
| Native Windows | Local staging checked on Linux. Native AIR execution, display, persistence and firewall behavior need Windows. |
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

For a native Windows trial the same owner must first run the verified
[Linux build](online-kit.md) using their own files, then run
`python3 tools/stage_windows.py` in the checkout. Use a private folder
on that owner's Windows computer containing Start Windows.cmd, the staged
build/windows folder and their local sdk folder with bin/adl.exe and its
runtime. Keep the layout intact. Never send the staged files to a tester.
Double-click **Start Windows.cmd**, choose 1 and repeat with 2. Verify the
checklist over local TCP first, then an existing trusted tunnel. Keep public
firewall access disabled. Record Windows version, DPI scaling and whether
resume works after restarting both processes. The Windows probe checks
connectivity only. The game bridge currently requires Linux.

# Direct play on Linux and Windows

Both players need a purchased Steam copy of Gazillionaire. Close the retail
game before installation. This unofficial build uses encrypted TCP without
Steam invitations, SSH or a separate server.

* **Windows x64** — Download the unsigned **direct.1-setup.exe** under Assets.
  Check its SHA-256. Run **Install and verify** once, even if you used the
  Steam playtest. This builds a separate client and reuses cached downloads.
  Allow 4 GB free and about 690 MiB for a fresh install. Keep this EXE as
  your launcher.
* **Linux** — Download the **gazillionaire-online-0.1.0-alpha.1.tar.gz** asset
  and check its SHA-256. Extract into a new writable folder. Use Python 3.13+
  with Tk and OpenSSL PSK support, Wine, Java 17 JDK, FFDec 24.1.1, Bash,
  curl, unzip and xdg-open. Run **Play Online** → **Install or rebuild**.
  Existing checkout users can rebuild just the updated client with
  `tools/build-client.sh` if the verified multiplayer build is already present.

## Host

1. For internet play, forward **TCP 27650** on your router to the same TCP
   port on your PC's LAN IPv4 address. Allow inbound TCP on that port in
   the host firewall. Limit it to your friend's public IP when possible.
   For same-LAN play skip router forwarding.
2. Choose **Host direct** in the launcher. On Windows enter the address
   beside the button first. Use your router's public IPv4 for internet
   play or your PC's LAN IPv4 for same-network play. To change the port,
   enter the address with a suffix such as `:27651` and forward that port.
3. Choose **Create lobby**, select Seat 2, and click **Copy**. Privately
   send the whole **GZ1-** code to that player. It contains your address
   and a secret seat key. Give each extra guest a different seat.

## Guest

Use **Join direct** in the launcher and paste the GZ1 invitation. On Windows
paste it in the box beside **Join direct** before clicking. The game opens
in the lobby automatically. Everyone clicks **Ready**, then the host clicks
**Start game**. Keep both launchers and game windows open.

## If it doesn't connect

* An invitation starting with a number is local. Save and exit, then use
  **Host direct** and create or resume the match to get a GZ1 code.
* A guest who disconnects can close the guest window, wait up to 30 seconds,
  and use **Join direct** again. After a host restarts or resumes, copy fresh
  codes. Close the host game to stop listening and remove unused forwarding.
* Only the host needs inbound TCP. Do not expose the local game port.
  The address field advertises where to connect. The direct listener uses
  all IPv4 interfaces while hosting. A forwarded port needs a reachable
  public IPv4 address. Carrier-grade NAT or another upstream router may
  prevent inbound connections. This build has no automatic relay.
* Tested across isolated virtual Ethernet interfaces with a Linux host
  and the Windows client under Wine. A residential internet game and a
  complete native Windows match still need verification.

# Private Linux host

The dedicated process runs the same ActionScript authority as the listen
host. It needs no local player or Steam account session. AIR still uses a
display, so this interim runner uses Wine and Xvfb with audio disabled. The
listener accepts only loopback TCP. Use a private authenticated tunnel for
each remote player as described in [Playing over TCP](play-online.md).

## Prepare a Debian host

1. Use an unprivileged account with its own writable home. Install Bash,
   util-linux, Wine capable of running the Windows AIR SDK's adl.exe, Xvfb,
   xauth and the [build dependencies](BUILD.md). Enable the distribution's
   32-bit Wine support if the local Wine installation needs it. Verify
   `wine --version` and `xvfb-run -a true` under the service account.
2. Build from the owner's local game. Run `tools/bootstrap.sh /path/to/Gazillionaire`,
   `tools/build.sh online` and `tools/build-server.sh`. Keep the SDK, data,
   binaries and state private. The server uses the same build as its clients.
3. Set `GAZ_STATE_DIR` to a dedicated absolute path owned by that account
   with mode 0700. The default is `build/dedicated`. Use a different path
   per game. If using a nondefault data directory, also set `GAZ_DATA_DIR`.
4. Run `tools/server.sh run` in the foreground. From a second shell with
   the same variables, use `tools/server.sh status` to check the JSON
   heartbeat. It fails if older than 12 seconds. Use `tools/server.sh stop`
   to request an orderly exit. The state directory lock excludes a second
   launcher. Never run the game as root.
5. Privately give each owner **one** line of the state directory's `seats`
   file. Each uses Join game, then Ready. Seat one starts.
   For a new game set GAZ_PLAYERS and GAZ_LEVEL from 2 through 6 in the
   service environment. Defaults are two seats and Novice (2). Saved games
   restore their own settings. The original game adds six AI opponents.
   After restart both must ready again. The port may change. Use the new
   line and update any tunnel. Session and seat credentials persist.

For optional systemd management see [the example unit](../deploy/gazillionaire-online.service).
It assumes an existing gazonline user and group and a readable local build
under /opt/gazillionaire-online including .local-data. Adapt paths before
installing the unit under /etc/systemd/system. Run `systemd-analyze verify`
on it, reload systemd with `systemctl daemon-reload` and start with
`systemctl start gazillionaire-online`. Stop with `systemctl stop gazillionaire-online`.
The unit keeps the state in /var/lib/gazillionaire-online. Check container
support for systemd filesystem namespaces before using it inside LXC.
The example has only been syntax checked. No Debian or LXC deployment has
been tested.

## Recovery and limits

The private match.log records commands and the original random results.
The server replays each entry before opening the port. A mismatched
fingerprint, corrupted entry or incomplete tail prevents startup. Preserve
the damaged directory and restore a known good backup made while stopped
with the same build. Keep credentials out of support reports. air.log
includes structured revision records and private diagnostics. Monitor disk
space and archive logs while stopped. The journal is capped at 8 MiB.
The server stops accepting commands when it cannot persist a change.
There is no power-loss guarantee, version migration or automatic repair.

Run `python3 tests/dedicated.py` after building for isolated local recovery
testing. It exercises both seats through setup, compares the complete market
screen after restart, checks duplicate rejection and refuses altered and
truncated copies. Full-match replay uses a separate deterministic fixture.

## Systemd and unprivileged container acceptance

On an authorized test host have an administrator create the gazonline
system account and group without a login shell. Keep the verified build
readable and executable by that group, outside /home. Do not point the
service at links into a developer's home. Give the service no write access
to the build. As an administrator in the intended guest only, after
reviewing the unit, use the following from /opt/gazillionaire-online.

```sh
install -m 0644 deploy/gazillionaire-online.service /etc/systemd/system/
systemd-analyze verify /etc/systemd/system/gazillionaire-online.service
systemctl daemon-reload
systemctl start gazillionaire-online
journalctl -u gazillionaire-online -n 60
runuser -u gazonline -- env GAZ_STATE_DIR=/var/lib/gazillionaire-online tools/server.sh status
```

Check that the port is loopback-only with `ss -ltn`. The unit's state
directory contains the prefix, air.log, live seats and persistent match.log.
Restrict journal and backup access to administrators. Stop the unit,
confirm exit and back up the stopped directory privately with permissions
preserved. Start again, retrieve fresh seat lines and compare the same turn,
private balances and pending choice. Test restoring a copy in a separate
private state directory. Never concatenate journals. The example leaves
automatic restarts disabled to avoid a loop on corrupt saves.

For Proxmox use a disposable **unprivileged** Debian guest with systemd,
persistent guest-local storage and no public game port. Have the operator
confirm the unprivileged flag and mapped ownership from the management
console. Inside the guest repeat the Debian prerequisites, foreground
smoke and unit checks. Verify the heartbeat, stop the service, reboot the
guest and start it again. Confirm the same journal replays. Check the event
log for namespace, Xvfb, Wine or filesystem denials. If the service cannot
start, record the failing directive or runtime error. Keep isolation in
place. Do not grant privileged container mode, host devices, extra capabilities
or an unconfined security profile as a workaround.

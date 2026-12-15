# Engineering constraints

* Preserve the purchased game, offline and hot-seat behavior, upstream MIT attribution and third-party rights. Never edit Steam files or commit generated source, assets, binaries, SDKs, saves or secrets.
* Run tools/bootstrap.sh --reuse-assets after reconstruction changes. Keep the original checksum, source cleanup and strict bytecode checks. Maintain an independent baseline target.
* Generate multiplayer overlays after preparation. Keep simulation in the original ActionScript. Validate local and remote intent on the same serial authority. Keep private state off the wire.
* Require loopback defaults, secure tunnels off-host and bounded input. Keep Steam optional. Never spoof AppIDs or bypass license checks.
* Run game tests muted with isolated prefixes and virtual displays. Keep normal launches unaffected. Record actual coverage and blockers in ROADMAP.md. Commit verified milestones separately. No pushes, deployment or public services without permission.

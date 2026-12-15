# Gazillionaire Online progress

2026-12-15, upstream 7667c9f. No release or deployment.

* **0 — Reconstruction verified.** Portable FFDec flashlib changed casts.
  Isolated export restored checksums. Nine tests, 9,120 scoped bodies,
  666,482 bytes and 4,822 normalized methods passed. 36 whole-class
  differences remain as upstream. AIR fixtures matched under Wine.
  Virtual-display checks reached the first single-player turn and a Week 1
  two-human market purchase and sale. No complete offline match yet.
* **Steam feasibility partial.** SDK 1.65, ownership, friends-only lobby,
  relay readiness and reliable self-P2P passed. Experimental Linux sidecar
  carried four requests and replies between AIR processes on the same account. Need another owner on another
  network for discovery, invites, remote exchange and relay verification.
  [Details](docs/steamworks-feasibility.md).
* **1 — Characterization in progress.** Candidate scan and screen review
  started. Complete alias, timer, event and intermediate save tracing.
* **2–3 — Quick market slice only.** Original handler hashes matched local
  and loopback TCP. Corrected nested loader startup race by waiting for Flex
  initialization. Two scripted peers verified rejection and reconnect. An independent
  AIR process then traded against the same AIR server through TcpTransport.
  Extend to partial amounts, finance, other actions, AI and complete turns.
* **4 — Pending.** Integrate the game clients, lobby, waiting, host/join,
  reconnect UI and Windows interoperability tests.
* **5 — Market checkpoint only.** Orderly restart, token continuity, replay
  rejection, incomplete pending file and corruption tests passed. Fixed a
  shared-array mutation that dropped session metadata. Validate other boundaries
  and revisions, test crash recovery and implement dedicated service.
* **6–7 — Pending.** Validate cross-network transport, migration, installer,
  uninstall, release packaging and full scripted match regression.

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
after sharing the session listener. Whole-match crash recovery, human UI and
additional seeds remain separate checks.

The mixed single-account test also passed the full local trace. The Steam
helper forwarded 62 pairs before restart and 2,323 afterward. A guided
launcher and route diagnostics are available for the pending two-owner test.

The [binding inventory](docs/action-coverage.md) accounts for all 519 clicks.
283 have a mapped operation, including equivalents. A 45-command fixture
matched the purchased and mod SWFs for finance, non-quick trading, warehouse
transfers, supply target and ticket price. Remaining branches are listed in
the inventory. Original file and account operations stay local.

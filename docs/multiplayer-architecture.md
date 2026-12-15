# Authority boundaries

The Steam build starts at doInit with offline preferences. initializeGame,
randomize_planets, set_up_players and select_player_ship build GameType.
Human slots are zero based. Opponents start at one. PlayerType and
Gazillionaire use Math.random. Keep both on the authority during simulation.
The old web build requires an unavailable backend.

## Mutation review

Run `python3 tools/action_inventory.py` after preparation. The current scan
lists 568 candidates, 104 with possible direct writes, including generated
callbacks and transitive callers. The TSV is an aid to manual inspection.
Aliased writes, computed calls and asynchronous continuations need separate
review. It is unsafe to expose those names as a remote dispatch table.

| Intent or transition | Original paths and constraints | Coverage |
|---|---|---|
| Setup and ships | initializeGame, set_up_players, select_player_ship, ship availability and financing | Setup and recovery |
| Immediate market trade | frm_Market_buy_sell, buy, sell. Resolve index, check cash, stock, holdings and capacity | Local and TCP fixture |
| Partial trade and storage | doAmount branches by screen, direction and selected row. Check dialog maximum and storage at the current planet | Partial trade and storage checks |
| Banking, loans, stocks | frm_Bank, frm_Loan, frm_ZinnLoan, frm_Stock and doAmount. Recompute cash, debt limits and shares | Finance differential checks |
| Crew, advertising, passengers, fuel, insurance and tax | Main menu, amount and confirmation callbacks. Apply activation gates, funds, capacity and due amounts | Operations differential checks |
| Special purchases, supply, facilities and auctions | frm_Supply_select and confirmation chains. Check planet, bid, ownership, price and inventory | Supply and positive bid checks, special outcomes open |
| Travel and events | frm_Travel2_exit stages 1–7. Bind answers to the current prompt and resume once | Full scripted match and affirmative decisions |
| Turn handoff and AI | frm_Travel3_load consumes playerOrder. Entries above 6 are opponents. Run opponent decisions, round economy and winner checks only here | Week 91 fixture and goal extension |

Consult [the code map](CODE_MAP.md), [market rules](MARKET.md),
[turns](TURNS.md), [events](EVENTS.md) and [save layout](SAVE_FORMAT.md).
Video timers, Flex controls, frame_globals, popup callbacks and selection
state live outside GameType. A serialized game alone cannot resume arbitrary
intermediate prompts. Avoid snapshots during unresolved callbacks.

## Historical market-only fixture (v1)

The overlay exposes a market authority and AIR ServerSocket listener for
a trusted fixture. A connection maps to a server-issued slot. Both paths
call MarketAuthority.submit synchronously. A validated transaction runs
the original handler on a candidate deserialized from current game bytes.
Only success replaces the canonical reference. This is tested for quick
trades alone. Existing UI references, transient fields and other screens
require review before expanding the boundary. The listener has no mechanism
to advance turns. The ordinary game UI still uses its original handlers.

Separate the local authority from future client presentation. Only project
the caller's private data. A listen host is trusted. Keep network framing
outside gameplay and require evidence from independent owners before releasing
a [Steam backend](steamworks-feasibility.md).

The independent AIR test peer selects TcpTransport directly or the experimental
SteamTransport. The latter talks only to a local C++ relay with one expected
Steam peer. Both implement GameTransport. The production decision remains
open until two authorized owners can exercise session establishment.

## Match authority

The v2 host loads Online.swf in an isolated application domain on the AIR
display list. TurnAuthority invokes an explicit subset of original methods.
Selection of a Flex ViewStack child runs the original show/hide callbacks,
including the scheduler, interest, payroll, fuel, fees, opponent purchases,
price changes, events, auction resolution and victory. validateNow settles
screen changes. Travel1 uses the game's fast path to stop the animation timer.
Popup selection has priority over the main screen. Travel2's selected layout
and visible buttons distinguish a choice from a report. Server-side slot,
revision and action checks precede dispatch. An unexpected error during a
command stops service so unacknowledged in-memory state is never served.
Full gameplay uses one persistent GameType reference, including transient
state that the earlier market-only copy approach could not retain.

The original WinGame3 No retires the current human and can continue scheduling
others. Only returning to NewOrContinue ends this match. First winner and
current owner are separate. The deterministic policy is test code, never
part of simulation. Clients receive no callable method names.

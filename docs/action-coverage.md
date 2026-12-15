# Action coverage

Run `python3 tools/action_coverage.py` after preparation. The full per-binding
inventory is written to ignored `build/action-coverage.tsv`. The generator
checks every compiled click callback against the descriptor list and every
catalog entry against its getter and click handler. No original code is copied
into this document. The pinned build has 519 click bindings, 141 rollovers,
141 rollouts, 55 show, 30 hide, 22 mouse-down, two each of mouse-up, mouse-move
and key-down, and three change bindings. 306 clicks have a mapped operation
or equivalent. 213 are unmapped, including duplicate visual targets, help,
file operations and unimplemented paths. These counts measure bindings,
not unique game rules or verified branches.

Each row gives the screen, UI event, entry point, direct calls, validation
focus, possible writes, RNG reachability, default visibility, dispatch
status, intent and equivalent trace count. An equivalent trace records
the same operation, not a physical click. Aliases, asynchronous dispatch,
screen transitions and generated property setters are not resolved
exhaustively. Calls such as doAmount branch on the previous screen, so their
write sets overestimate any one action. A control is usable only at its
matching phase, under a visible, enabled parent path. The catalog never
accepts a method name from a peer. Original handlers remain responsible for
resource tests and may produce a rejection dialog.

| Family | Validation and effect | Exercised |
|---|---|---|
| Setup | Non-tutorial level, two slots, planet replacement, ship availability, financing and default names | Novice, replacement and both ships |
| Trading | Row lookup, quick-mode holdings, original amount and cash checks | Quick and partial, one-ton round trip |
| Warehouse and supply | Planet, row, inventory, capacity and marker | Store, retrieve, target |
| Finance | Balances and available credit, interest, Zinn debt | Maximum preset, deposit, withdraw, borrow and repay |
| Operations | Pickup flag, ticket, fuel capacity and wages | Fares, wages, fuel, passengers |
| Travel | Debt gates, destination, timer skip, auction, arrival and departure | Pass bids, bankruptcy, reports and decisions |
| Scheduler | Human and opponent ordering, AI reports, week economy, net worth | Six AI, first winner and game exit |
| Other operations | Stock, ads, special actions, taxes, insurance, exploration, charts | Catalog controls, branch coverage pending |
| Files and options | Local saves, web functions and preferences | Excluded from network dispatch |

The tests cover one deterministic full path. Positive bids, alternate event
answers, tutorial gates, target escalation and every special outcome remain
untested. See the [turn lifecycle](TURNS.md), [event rules](EVENTS.md) and
[architecture](multiplayer-architecture.md) for continuations.

Planet replacement uses the original two screens. Only indices 0–6 select
a system slot. In the replacement dialog index 0 retains it and 1–7 use
the current alternatives. Continue is rejected while choosing. The amount
presets only update the field. A separate confirmation executes doAmount.
The 48-command comparison covers a replacement and the upper preset.
Row-specific counts for Market use explicit selections. The 307 quick trades
use commodity IDs, so their transient row cannot be inferred from the log.

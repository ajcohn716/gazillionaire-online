# Action coverage

Run `python3 tools/action_coverage.py` after preparation. The full per-binding
inventory is written to ignored `build/action-coverage.tsv`. The generator
checks every compiled click callback against the descriptor list and every
catalog entry against its getter and click handler. No original code is copied
into this document. The pinned build has 519 click bindings, 141 rollovers,
141 rollouts, 55 show, 30 hide, 22 mouse-down, two each of mouse-up, mouse-move
and key-down, and three change bindings. The audit checks that 519 unique
click callbacks have a disposition, failing on unclassified operations. Each
row in [the generated local table](../build/action-coverage.tsv) includes
classification and the primary callback for a duplicate. Run the generator
in a prepared checkout to see individual rows. No generated game code is
included in the kit.

| Classification | Bindings | Treatment |
|---|---:|---|
| Authoritative gameplay mutation | 221 | Includes pending input, setup and transitions which can trigger game logic |
| Read-only gameplay information | 93 | Includes host-managed report state, help and exits from reports |
| Client-local presentation or navigation | 9 | Static text reveals, including arrival details |
| Offline-exclusive functionality | 47 | Original shell, local saves, tutorial, preferences, one-player launch |
| Duplicate operation | 149 | Same screen and callback body after whitespace, this qualifier and sound cleanup normalization, or gated Continue label |
| Dead or unreachable code | 0 | No assumption of dead code from missing test hits |

There are 337 direct or equivalent mappings. Of 213 formerly unmapped
bindings, 31 acquired mappings. The remaining 182 comprise 100 duplicates,
47 offline controls, 26 help targets and nine text reveals. No independent
online mutation is in that remainder. This is a static route audit. A
mapped control can still fail a visibility check or enter an untested branch.
The tutorial More action changes activation but requires the excluded
tutorial level. The offline File shell is narrowed to Shortcuts and Back.
Slot saves, web saves and destructive file actions are never accepted.
Quick toggles run on the host because they affect deposits, costs and
decisions. Travel6 extra text is folded into its report. Chart selections
advance host display state only. Static help overlays remain outside the
multiplayer interface.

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
| Setup | Non-tutorial level, two to six slots, planet replacement, ship availability, financing and default names | Novice, replacement and both ships |
| Trading | Row lookup, quick-mode holdings, original amount and cash checks | Quick and partial, one-ton round trip |
| Warehouse and supply | Planet, row, inventory, capacity and marker | Store, retrieve, target |
| Finance | Balances and available credit, interest, Zinn debt | Maximum preset, deposit, withdraw, borrow and repay |
| Operations | Pickup flag, ticket, fuel capacity and wages | Fares, wages, fuel, passengers |
| Travel | Debt gates, destination, timer skip, auction, arrival and departure | Pass bids, bankruptcy, reports and decisions |
| Scheduler | Human and opponent ordering, AI reports, week economy, net worth | Six AI, first winner and game exit |
| Other operations | Stock, ads, special actions, taxes, insurance, exploration, charts | Stocks, ads, insurance, tax notice, weather and charts in differential test |
| Files and options | Local saves, web functions and preferences | Excluded from network dispatch |

One deterministic full path is covered. Alternate runs accepted 12 event
offers, submitted four one-unit bids and raised the goal to 10 million in
week 92. Winning a bid, each special outcome and further escalations still
need targeted tests. See the [turn lifecycle](TURNS.md), [event rules](EVENTS.md) and
[architecture](multiplayer-architecture.md) for continuations.

Planet replacement uses the original two screens. Only indices 0–6 select
a system slot. In the replacement dialog index 0 retains it and 1–7 use
the current alternatives. Continue is rejected while choosing. The amount
presets only update the field. A separate confirmation executes doAmount.
The 301-command comparison covers all planet slot and replacement indices,
all twelve ship previews, all three amount presets, both grids with 18 rows,
every supply target and all advertising levels. Supply now reads the
original filtered display rows and reports the marked planet. The fixture
checks an empty cargo filter against the full grid.
Row-specific counts for Market use explicit selections. The 307 quick trades
use commodity IDs, so their transient row cannot be inferred from the log.

## Evidence for authoritative bindings

The private test run has matching operation traces for 210 of the 221
authoritative rows. Run `python3 tools/action_coverage.py --require-evidence`
after [the regression suite](testing.md) to check this boundary. The eleven
rows outside the action trace are explicit server transitions.

* Five difficulty and five human-count bindings run during construction,
  before the first revision. The dedicated test starts and restores levels
  2–6 paired with 2–6 humans, plus Novice with six humans. It checks the
  saved level, seat count, private view and credentials on restart.
* The Travel1 image invokes fast travel. The authority automatically calls
  the same handler during settling. No animation command is accepted from
  a player. The transition log combines this step with the preceding action.

The debt branch exercised cancel, another destination, yes and a Special
action at week 69. The stock crash and final human victory at 10 billion
use test-only antecedent state. The original handlers remove the holding
and retire the winning player. This does not exercise earning that amount.
The counts describe operation equivalents. One handler may have multiple
layouts, labels, economic preconditions and outcomes. A trace hit cannot
prove every such branch. Ship details, supply and inventory filters, and
warehouse reports are counted as information even where the current
panel or selected row is held by the host.

## Non-click audit

* The other 398 descriptor events have their own rows. The 55 show and 30
  hide callbacks run inside the original host ViewStack. The visible popup
  takes precedence. A nested ship confirmation and the alternative planet
  list override their parent screen. Arrival, departure, payroll, interest,
  auctions, debt gates and victory run through these original continuations.
* The 141 rollovers, 141 rollouts, 22 mouse-down, two mouse-up and two
  mouse-move bindings are pointer feedback and dragging. Static call
  traversal found no direct simulation writes or random draws from these
  roots. Three changes handle language and popup presentation.
* The two Enter bindings in AmountNew and NotesNew can bypass the click
  dispatcher. The generated online overlay disables their focus timers
  and Enter handlers when attached to TurnAuthority. Other builds retain
  their original code. Only the host loader creates the game and both
  mouse flags are disabled. The joining client renders text and a bounded
  button list. It has no application loader in its join path.
* Travel1 owns the 20 ms timer. Its original fast path stops it and removes
  the completion listener before selecting Travel2. The video timeouts
  clear or refresh assets. Stage Escape affects fullscreen. Legacy URL
  completions handle accounts and saves outside the Steam match path.
  GameType, PlayerType and OpponentType have no timer registrations.
* The authority drives Travel3's player order, opponent actions, week
  advancement and victory checks. Two Gazillionaire and one PlayerType
  random sites are asserted during overlay generation. Travel2 choices
  use the selected layout's visible controls. WinGame3 now accepts the
  original continue-after-victory branch as well as retirement. First winner
  remains separate from current owner. Rare event combinations, repeated
  target escalation and every timer interleaving lack exhaustive runtime
  verification. See [turns](TURNS.md) and [events](EVENTS.md).

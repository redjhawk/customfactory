# The focus moves on while the request in focus only waits for people: technical specification

Functional specification: [functional.md](functional.md). Issue #212 (part of #211). Refines `requestFocus` of [supervisor-queue-priority](../supervisor-queue-priority/technical.md) (TS-QUEUEPRIO-005).

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. See Design.
- **Bash scripts, templates, prompts, skills**: not affected. `factory supervise --dry-run` passes through already; no prompt describes the focus.
- **Persistence, migrations, API contract, components**: not affected. Nothing is stored between passes (FR-FOCUSWAIT-004); one component, no contract file; nothing hard to undo.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md` (its *One request at a time* bullet says the request "keeps the focus while it has an issue in the factory"), the supervisor header comment, a `changelog.d/` fragment.

## Design

All rules are pure functions exported from `core/bin/supervisor.mjs`; `main()` reads GitHub, calls them and prints.

### `decide`: expose what an issue waits for

In the `waiting-issue`/`base-bug` branch (`waiting for #N`, line ~191) the returned `none(...)` gets `extra = { waitingOn: Number(m.waiting_on) }`. No other decision changes. `busy` keeps its meaning (a place in development).

### `waitsForPerson(decisions)` (new, exported)

`decisions`: the list `main()` builds (`{ issue, action, busy, waitingOn? }`, after `applyGlobalLimit` and the probe). Returns a `Set` of issue numbers that wait for a person (FR-FOCUSWAIT-002, rule 1):

- A decision with no `waitingOn` waits for a person exactly when `busy` is false (the `none(..., false)` cases and `give-up`; `relaunch`, `repair` and the busy `none` cases go on).
- A decision with `waitingOn: N` waits for a person exactly when issue N is among the decisions and waits for a person (recursive). N not in the factory, a cycle, a self-reference or an unreadable issue: goes on (conservative: the request keeps the focus).
- Pure, no I/O; the walk keeps a visited set per start, so a cycle ends.

### Failure flow: unreadable state

In `main()`, the per-issue read of comments/runs/blocker state is wrapped: on a thrown error the issue gets `{ issue, labels, action: 'none', busy: true, why: 'state unreadable: <message>' }`. It goes on without the owner (FR-FOCUSWAIT failure flow): its request keeps the focus and it takes a place, as a running issue does. Today such an error aborts the pass; this makes it local to the issue.

### `requestFocus(candidates, inFactory, requestOf, rankOfRequest, isAi, isBaseBug, waits = new Set())`

`waits`: numbers of `inFactory` issues that wait for a person. With the default, behaviour is exactly today's (existing callers and tests stay valid).

- `ranked(ns)` as today (base bugs and requests without a launchable rank are left out).
- `withCandidate` = `ranked(candidate numbers)`.
- `goesOn` = requests of `ranked(inFactory.filter(n => !waits.has(n)))`.
- `started` = `goesOn` ∪ (requests of `ranked(inFactory)` that are in `withCandidate`). So a request with an issue in the factory and a candidate keeps the focus even if all its issues wait (FR-FOCUSWAIT-003); a request whose issues all wait and that has no candidate is not in `started` (FR-FOCUSWAIT-001); a request with a going-on issue is in `started` (FR-FOCUSWAIT-003, 004).
- `focus` = `first(started)` if not empty, else `first(waiting)` (requests of candidates), else `null`: the same order key `(rank, owner before AI, number)` for the choice (FR-FOCUSWAIT-001, 004). Nothing is remembered: the result depends only on the arguments.
- `waitingRequests`: for each request in `ranked(inFactory)` that is not in `started`, `{ request, issues }` with its open issues in the factory (`ranked`-consistent: the issues whose `requestOf` is the request and that are not base bugs), highest number first, listed once; sorted by request number.
- `ready`/`held` as today; the held reason `request #F comes first (this is #R's)` names the actual focus (FR-FOCUSWAIT-003).
- Returns `{ ready, held, focus }`, the shape existing callers and tests compare exactly. The choice is the internal `chooseFocus(...)` (same arguments, returns `{ focus, waitingRequests }`), and the split into ready and held is the internal `holdOthers(candidates, focus, requestOf, isBaseBug)`; `requestFocus` combines them.

### `planQueue({ …, waits })`

Calls `chooseFocus` with `waits`, then `holdOthers`, and returns `waitingRequests` and `focus`. With `byRequest` false it returns `waitingRequests: []` and `focus: null`, so there is no `waits for the owner` line and no change of order (FR-FOCUSWAIT-007).

### `waitLines(waitingRequests, focus)` (new, exported)

One line per entry: `request #A waits for the owner (#X, #Y, …); next: request #B`, or `next: none` when `focus` is `null` (FR-FOCUSWAIT-005). Issue numbers are written `#N`, joined by `, `.

### `main()`

1. After `applyGlobalLimit` (and the probe, which only turns relaunch/repair into busy `none`), `waits = waitsForPerson(decisions)`.
2. In the `free > 0` branch, `planQueue({ …, waits })`; `waitLines(plan.waitingRequests, plan.focus)` is printed after `aiLines` (the queue lines are shown only when a place is free, as today; with no free place nothing is read or printed).
3. `--dry-run` prints the same lines and writes nothing; the focus move itself writes nothing, so no issue is stopped, relabelled or commented (FR-FOCUSWAIT-008).
4. `busy` counts only `d.busy` decisions: an issue that waits for a person is `busy: false`, so `FACTORY_MAX_ACTIVE` is unchanged (FR-FOCUSWAIT-006).

### Errors, concurrency, compatibility

- Unreadable request or labels: `requestOf` gives `null` (loose issue) as today. Unreadable issue state: above.
- Passes are serialized by the workflow's concurrency group; the functions have no shared state.
- Backward compatible: no label, variable or file format changes. Owners see the focus move where the queue stood still before.

## Refactoring

None beyond the added parameter of `requestFocus`.

## Files to change

- `core/bin/supervisor.mjs`: `decide` (`waitingOn`), `waitsForPerson`, `requestFocus`, `planQueue`, `waitLines`, `main`; header comment lines 26-27 (replace "until the request in focus has no issue left in the factory" with: the focus passes to the next request while every open issue of the request in focus waits for a person, and comes back once it has work again) and the `requestFocus` doc comment.
- `core/docs/WORKFLOW.md`: *One request at a time* (long lines ~108, 110): the rule, the return of the focus by the existing order, and the literal line `request #118 waits for the owner (#196, #193, #134); next: request #122` in the summary examples.
- `docs/OPERATING.md`: the **One request at a time** bullet (line 17) agrees with it.
- `changelog.d/<fragment>.md`: the text of FR-FOCUSWAIT-009, in the format of the existing fragments (read one and `tests/changelog.test.sh` first).
- `tests/supervisor.test.mjs`: unit tests.
- `tests/supervisor-focus-waits.test.sh` (new): integration and doc tests.

Manual follow-ups: none.

## Test files per test case

Integration tests follow `tests/supervisor-priority.test.sh`: `node core/bin/supervisor.mjs` in a temporary directory with a fake `gh` (fixture directory, logs every call, fails on writes it was not told to allow) and fake `claude`; a plain run is one pass (`--once` of the test cases), `--dry-run` skips the writes.

| TC | File |
|---|---|
| TC-001, 003, 005 to 010, 012 to 18, 021, 022, 024, 027, 032 | `tests/supervisor.test.mjs` (unit; TC-001, 003, 005, 006, 010, 012 to 018, 032 on `requestFocus`/`planQueue`; TC-007 to 009, 014 on `decide` + `waitsForPerson`; TC-021, 022, 024, 027 on `planQueue` + `waitLines`) |
| TC-015 | `tests/supervisor.test.mjs` for the focus effect of a `busy` decision; the read failure itself in `tests/supervisor-focus-waits.test.sh` (fake `gh` fails for one issue) |
| TC-002, 004, 011, 019, 020, 023, 025, 026, 028 | `tests/supervisor-focus-waits.test.sh` (integration) |
| TC-029, 030, 031 | `tests/supervisor-focus-waits.test.sh` (doc checks with `grep`; TC-031 also passes `tests/changelog.test.sh`) |

TC-016 to TC-018 pass "waited" only as fixture history: the functions take no history, which is the point of FR-FOCUSWAIT-004.

## Technical IDs

- **TS-FOCUSWAIT-001** (`decide` exposes `waitingOn`, `waitsForPerson`, chains, cycles, unreadable state): FR-FOCUSWAIT-002, FR-FOCUSWAIT-001.
- **TS-FOCUSWAIT-002** (`requestFocus`/`planQueue` choose the focus without the waiting requests, return `waitingRequests`; no memory between passes): FR-FOCUSWAIT-001, FR-FOCUSWAIT-003, FR-FOCUSWAIT-004, FR-FOCUSWAIT-007.
- **TS-FOCUSWAIT-003** (`waitLines`, `main()` summary and dry run): FR-FOCUSWAIT-005, FR-FOCUSWAIT-007.
- **TS-FOCUSWAIT-004** (`busy` unchanged, no write on a focus move): FR-FOCUSWAIT-006, FR-FOCUSWAIT-008.
- **TS-FOCUSWAIT-005** (WORKFLOW.md, OPERATING.md, header comment, changelog fragment): FR-FOCUSWAIT-009.

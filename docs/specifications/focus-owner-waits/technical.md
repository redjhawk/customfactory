# The focus moves on when a wait cannot end without the owner: technical specification

Functional specification: [functional.md](functional.md). Issue #276 (part of #271). Builds on #275 ([awaited-issue-first](../awaited-issue-first/technical.md), `awaitedIssues` and its readers, on the base branch) and refines `waitsForPerson` of [focus-waits-for-people](../focus-waits-for-people/technical.md). Change folder test cases: `TC-001`..`TC-045`.

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. A new pure walk `ownerWaits` classifies each stopped waiting issue; `holdReason` gives the cause of a held issue; `main` adds the issues whose wait cannot end to `waits` before `planQueue` and prints the cause lines.
- **Bash scripts, prompts, skills, evals, `install.sh`, templates, workflows**: not affected. `factory supervise --dry-run` already passes through.
- **Persistence, migrations, API contract, components**: not affected. One component, no contract file. Nothing is stored between passes (FR-OWNERWAIT-010); the walk only reads GitHub; nothing is written, relabelled, commented or stopped (FR-OWNERWAIT-011). Nothing hard to undo.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GLOSSARY.md`, header comment of the supervisor, a changelog fragment.

## Design

All rules are pure functions exported from `core/bin/supervisor.mjs`; `main()` reads GitHub, calls them and prints. `waitsForPerson`, `requestFocus`, `chooseFocus`, `planQueue`, `awaitedIssues` and `waitLines` keep their signatures and behaviour: the focus code already takes `waits` as a set of issue numbers, and this change only puts more issues in it.

### `holdReason(issue, { trusted, rules, requestOf, requestLabels })` (new, exported)

The cause of an open issue never in the factory, or `null` when it is not held. First match wins, in the order `launchCandidates` and `gateByPriority` use today, so the cause equals the `not launched` reason:

1. `awaitedReason(issue, trusted)`: `author not trusted`, `label <excluding label>` (not `factory-hold`), `label factory:tickets`.
2. `factory-hold` in the labels: `WHY.hold` (`label factory-hold`).
3. a label of `rules.skip`: `label <name>`.
4. `r = requestOf(issue.number)`; when `r != null` and `priorityOf(requestLabels(r)).state` is `none`, `wont` or `conflict`: `WHY[state]`.
5. else `null`.

Not held, on purpose: `no label <require>`, `blocked by`, `request #N comes first`, a run queued or started recently. These end or move without the owner (rule 6 of the issue: when in doubt the wait goes on).

### `ownerWaits({ waiting, open, inFactory, waits, subIssues, blockers, holdReason })` (new, exported, pure)

- `waiting`: `Map(stopped waiting issue → waitingOn)`, as for `awaitedIssues`. `open`: `Map(number → issue)`. `inFactory`: `Set` of numbers. `waits`: `Set` from `waitsForPerson(decisions)`. `subIssues(n)`, `blockers(n)`: as for `awaitedIssues` (`[{number, state}]` or throw). `holdReason(issue)`: closure over the arguments above.
- Returns `{ blocked: Set<number>, held: Array<{ waiter, held, why }>, cycles: Array<{ members, waiters }> }`:
  - `blocked`: starts whose wait cannot end without the owner;
  - `held`: one entry per blocked start #W and held issue #H it reaches, sorted by `waiter` then `held`;
  - `cycles`: one entry per distinct cycle (key: its members sorted), `members` ascending, `waiters` the blocked starts outside the cycle that reach it, ascending.
- Each start `w` of `waiting` is walked on its own: `visit(n, path)` returns `{ goesOn, held: Map(H → why), cycles: [members] }`:
  1. `n` in `path` (including `n` = the start waiting for itself): the cycle is `path` from `n` on; `members` = its numbers without split issues (issues with sub-issues); `{ goesOn: false, held: ∅, cycles: [members] }`.
  2. `n` not in `open` (closed or beyond the list): `goesOn` (the wait ends or the list is incomplete).
  3. `n` in `waiting` (a stopped waiting issue): `visit(waiting.get(n), path + n)`.
  4. `subIssues(n)`; a throw: `goesOn` (FR-OWNERWAIT-009). Sub-issues present: split issue. With no open sub-issue: `goesOn` (it is about to close). Else combine the results of `visit(s, path + n)` for the open ones.
  5. `n` in the factory, not waiting, no sub-issues: `goesOn` unless `waits.has(n)` (it waits for a person as today): then `{ goesOn: false, held: ∅, cycles: [] }`. A request that is running, queued, relaunched, resumed or retried has `waits` false, so it goes on (FR-OWNERWAIT-003).
  6. `n` never in the factory, no sub-issues: `why = holdReason(open.get(n))`; when not `null`: `{ goesOn: false, held: {n → why}, cycles: [] }`. Else `blockers(n)` (a throw: `goesOn`); with no open dependency: `goesOn` (it can be launched); else combine the results of `visit(b, path + n)` for the open dependencies.
  - Combine (FR-OWNERWAIT-003, 004): `goesOn` as soon as one child goesOn; else the union of the held maps and of the cycles.
- `w` is in `blocked` when its result is `!goesOn` and has at least one held issue or cycle. A result with neither (only an issue that waits for a person as today) is already in `waits` and gets no line.
- Per start a memo of finished nodes avoids re-reading and exponential walks. A node finished while a cycle was cut may be reused from another branch of the same start; the graphs are small and the combine makes `goesOn` win, so this is accepted.
- No I/O in the function: reads are the injected callbacks, whose errors it catches.

### Cause lines: `ownerWaitLines(result)` (new, exported)

Returns the lines, in this order (FR-OWNERWAIT-006, 007):

1. `#W waits for #H: <why>` per `held` entry (sorted by #W then #H).
2. `#A, #B wait for each other` per cycle, sorted by lowest member; `#A waits for itself` for a one-member cycle.
3. `#W waits for #A, #B, which wait for each other` per cycle and waiter #W, sorted by #W then lowest member; a start that is a member of the cycle gets no such line.

Lines are produced once per pass from the result, so they never repeat (TC-041).

### Readers

`awaitedReaders` already caches `subIssues` per pass; it also caches a failure (the stored error is thrown again), so a read that fails costs one `gh` call per pass although `awaitedIssues` and `ownerWaits` both walk. `main` reuses the readers for both walks. The `awaited: #N not followed, ...` line of `awaitedIssues` stays; `ownerWaits` writes none (FR-OWNERWAIT-009).

### `main()`

Inside the existing `if (free > 0)` block, after `awaitedIssues` and before `planQueue`:

1. `lookups = lookupRequests()` already exists; `rules = queueRules()`.
2. `const owner = ownerWaits({ waiting, open: openByNumber, inFactory: stage-labelled numbers, waits, ...readers, holdReason: (i) => holdReason(i, { trusted, rules, requestOf, requestLabels: requestOf.labels }) })`.
3. `planQueue({ …, waits: new Set([...waits, ...owner.blocked]) })`: the focus moves on by FR-FOCUSWAIT-001 when every issue of the request waits and it has no candidate; `waitLines` lists these issues (FR-OWNERWAIT-005). The `busy` count and `FACTORY_MAX_ACTIVE` are unchanged: these decisions stay `busy: false`.
4. `ownerWaitLines(owner)` printed after `focusLines` and before `awaitedLines`. With `FACTORY_QUEUE_BY_REQUEST=off` `planQueue` returns no `waitingRequests` and no focus, so only the cause lines show (FR-OWNERWAIT-008).
5. `--dry-run` prints the same and writes nothing (FR-OWNERWAIT-011). The cause lines depend only on this pass's reads, so removing the label or giving a priority drops the line and the wait at the next pass, with no memory of the wait (FR-OWNERWAIT-010).
6. The walk runs only with a free place, as the queue lines do today; with no free place nothing is read or printed.

### Errors, concurrency, compatibility

- A failed read makes that path go on: no cause line, the pass finishes (FR-OWNERWAIT-009).
- Passes are serialised by the workflow's concurrency group; the functions share no state.
- Behaviour change: a request whose issues only wait for held issues or in a cycle no longer holds the focus. Existing tests that pinned "the request keeps the focus" for such waits are updated by the tests stage only where they pinned the old behaviour. Unit tests of `waitsForPerson` (a cycle goes on) stay valid, as the function is unchanged.

## Refactoring

None. `awaitedReader` failure caching is part of the feature (one read per pass for two walks).

## Files to change

| File | Change |
|---|---|
| `core/bin/supervisor.mjs` | `holdReason`, `ownerWaits`, `ownerWaitLines`; `awaitedReaders` (cache failures); `main` (walk, union into `waits`, lines); header comment lines on the focus (FR-OWNERWAIT-012) |
| `core/docs/WORKFLOW.md` | *One request at a time*: held issue and circular wait count as waiting for the owner; examples `#228 waits for #242: label factory-hold` and `#12, #15 wait for each other` (FR-OWNERWAIT-012) |
| `docs/OPERATING.md` | what the owner does for a held issue and for a circular wait (FR-OWNERWAIT-013) |
| `docs/GLOSSARY.md` | **Issue that waits for a person** (FR-OWNERWAIT-014) |
| `changelog.d/276.md` | `Step: minor`, `### Changes`, the sentence of FR-OWNERWAIT-015 exactly; format as `changelog.d/275.md`, check with `tools/release.sh check` |
| `tests/supervisor-owner-waits.test.sh` | new: all test cases |
| `tests/supervisor.test.mjs` | unit tests of `holdReason`, `ownerWaits`, `ownerWaitLines` |
| existing supervisor tests | update an expected value only where it pinned the old focus for such a wait |

Manual follow-ups: none.

## Test files per test case

| Cases | File |
|---|---|
| TC-001..TC-041 | `tests/supervisor-owner-waits.test.sh` (real `core/bin/supervisor.mjs`, one pass per run, fake `gh` and `claude` as in `tests/supervisor-focus-waits.test.sh` and `tests/supervisor-awaited-issue.test.sh`: serves `issues/N/sub_issues`, `dependencies/blocked_by`, `parent`; a failing read is a fake `gh` exit 1; `--dry-run` and `FACTORY_QUEUE_BY_REQUEST=off` per case; the recorded `gh` calls show the writes) |
| TC-042..TC-045 | `tests/supervisor-owner-waits.test.sh` (file checks of `core/docs/WORKFLOW.md`, `core/bin/supervisor.mjs`, `docs/OPERATING.md`, `docs/GLOSSARY.md`, `changelog.d/`) |
| TC-007..TC-017, TC-022..TC-024, TC-028..TC-032 (also, as unit tests of the pure logic) | `tests/supervisor.test.mjs` |

## Technical IDs

| ID | Description | Covers |
|---|---|---|
| TS-OWNERWAIT-001 | `holdReason`: the cause of a held issue, in the order of today's `not launched` reasons | FR-OWNERWAIT-001, 006 |
| TS-OWNERWAIT-002 | `ownerWaits`: the walk through stopped waiting issues, split issues (open sub-issues), open dependencies of issues never launched; held issue, cycle (including self-wait), goes-on dominance, unreadable reads go on | FR-OWNERWAIT-001, 002, 003, 004, 009 |
| TS-OWNERWAIT-003 | `main`: `waits` ∪ `blocked` into `planQueue`; the focus passes by the existing rules; no precedence for having waited; no free place, no walk | FR-OWNERWAIT-005, 010 |
| TS-OWNERWAIT-004 | `ownerWaitLines` and the summary, also with `FACTORY_QUEUE_BY_REQUEST=off` and in `--dry-run`; no comment, label or stop | FR-OWNERWAIT-006, 007, 008, 011 |
| TS-OWNERWAIT-005 | WORKFLOW.md, OPERATING.md, GLOSSARY.md, header comment, changelog fragment | FR-OWNERWAIT-012, 013, 014, 015 |

## Risks

- A wait counted as blocked that would have moved: bounded by the conservative rules (any unreadable read, any issue that can be launched, running or resumed makes the wait go on) and by `holdReason` using exactly today's `not launched` reasons.
- A held issue the owner does not see: the cause line names it on every pass in which the queue lines are shown.
- More API reads on a pass with stopped waiting issues: the readers are cached, failures included.

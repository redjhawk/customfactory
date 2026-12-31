# The issue that stopped issues wait for is launched first: technical specification

Functional specification: [functional.md](functional.md). Issue #275 (part of #271, builds on #274 which is on the base branch: [waiting-issue-place](../waiting-issue-place/technical.md)). Change folder test cases: `TC-001`..`TC-049`.

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. A new pure walk finds the awaited issues; `planQueue` exempts them from the request in focus and from the focus choice and adds their waiters to the held reasons; `launchQueue` puts them after base bugs and before the rest; `launchComment` names the waiters; `main` reads, plans and prints.
- **Bash scripts, prompts, skills, evals, `install.sh`, templates, workflows**: not affected.
- **Persistence, migrations, API contract, components**: not affected. One component, no contract file. State is GitHub itself; the walk only reads. Nothing is written or deleted that was not before (an awaited issue gets the ordinary launch comment and dispatch, with one more sentence). A wrong launch costs one run. No refactoring.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GLOSSARY.md`, header comment of the supervisor, a changelog fragment.

## Design

### The walk: `awaitedIssues`

New pure exported function in `core/bin/supervisor.mjs`:

```
awaitedIssues({ waiting, open, inFactory, subIssues, blockers })
  → { awaited: Map<number, number[]>, reachedInFactory: Set<number> }
```

- `waiting`: `Map(issue → waitingOn)` of the pass's decisions that have `waitingOn != null` (stopped waiting issues: `waiting-issue` or `base-bug`, no owner comment after the stop, waited-for issue not closed; set by `decide`, #274). Ended waits, other stops and holds have no `waitingOn` and start no walk (FR-AWAITED-002).
- `open`: `Map(number → issue)` of the open issues of the pass (`openIssues`, with `labels` and `body`). `inFactory`: numbers of the open issues with a stage label (any, held or not).
- `subIssues(n)`: array of `{ number, state }` or throws. `blockers(n)`: array of `{ number, state }` or throws.
- Each stopped waiting issue `w` is a start, walked on its own with its own `seen` set: `visit(waiting.get(w), w)`. `visit(n, w)`:
  1. already seen or not in `open` (closed, or beyond the list): stop.
  2. `n` in the factory: when it is itself in `waiting`, go on with `visit(waiting.get(n), w)` (chain, FR-AWAITED-001); else add it to `reachedInFactory` and stop. It is never awaited.
  3. else (open, never in the factory): read `subIssues(n)`; on a throw, stop (FR-AWAITED-014: `n` is neither awaited nor expanded). With at least one sub-issue `n` is a split issue: `visit(s, w)` for each OPEN sub-issue, and `n` is not awaited itself. Without sub-issues `n` is awaited by `w` (`awaited.get(n)` gains `w`) and its dependencies are read with `blockers(n)` (a throw leaves `n` awaited and expands nothing): `visit(b, w)` for each OPEN dependency `b` in `open`.
- The waiters of an awaited issue are the sorted, unique starts that reached it. Cycles end through `seen`.

`main` supplies the readers:

- `subIssues(n)`: `ghJson(['api', 'repos/<repo>/issues/<n>/sub_issues?per_page=100'])` (one page: more than 100 sub-issues of one issue is not expected), states upper-cased, cached per pass. A non-zero exit throws.
- `blockers(n)`: the native `blocked_by` dependencies (an unavailable API counts as none, as in `nativeBlockers`) plus `blockersInBody(open.get(n).body)` ("Blocked by" and "Depends on" sections) with each state read by `issueState`; an `UNKNOWN` state (unreadable) is skipped, so it is not followed (FR-AWAITED-014).

The walk runs only inside the existing `if (free > 0)` block of `main`, before `planQueue`: with no free place (including `FACTORY_MAX_ACTIVE=0`, FR-AWAITED-011) nothing is read and nothing launched. Cost: at most one `sub_issues` call and the dependency reads per never-launched issue on a walk, cached.

### Queue (`planQueue`, `launchQueue`)

`planQueue` gets a new optional parameter `awaited = new Map()` and returns `awaited` (the set of ready awaited candidates, as `Set`).

- Gate and dependencies (`gateByPriority`, `unblocked`) are unchanged, so an awaited issue whose request has no, `wont` or conflicting priority, or with an open dependency, keeps its reason (FR-AWAITED-005).
- `holdOthers` and `chooseFocus` get the predicate `exempt(n) = isBaseBug(n) || awaited.has(n)` in the place of `isBaseBug`: an awaited candidate is never held with `request #N comes first` (FR-AWAITED-003) and does not make its request a focus candidate or a waiting request. An awaited issue of the request in focus is ready as any candidate.
- `requestFocus` (exported) keeps its signature.

`launchQueue(candidates, ranking, order, ranks, kinds, awaited = new Set())`: the sort key becomes base bug (0), awaited (1), the rest (2), then as today. Between two awaited issues the key is `prio` (`ranks`, none last) then the lowest number, not the agent's ranking, request order, age (FR-AWAITED-008). With `FACTORY_QUEUE_BY_REQUEST=off` the walk and the order are the same, only `holdOthers` is skipped as today (FR-AWAITED-010). `formatQueue` is unchanged: awaited issues appear in the sorted queue with their `(priority)` (FR-AWAITED-009).

### `main`

1. Inside `if (free > 0)`: build `waiting` from `decisions`, run `awaitedIssues`; `inFactoryForFocus = inFactory` minus `reachedInFactory` (FR-AWAITED-013: an in-factory issue that stopped issues wait for does not count for its request; the chain issues themselves, such as #228, still count). Pass `awaited` and `inFactoryForFocus` to `planQueue`. Pass `plan.awaited` and `kinds` to `launchQueue`.
2. Held lines: every `left` entry (priority, blocked, label or recently-launched reasons) of an awaited issue gets `; #A, #B wait for it` appended, lowest number first (FR-AWAITED-006). An awaited issue that `launchCandidates` omits silently today gets a line with its reason: `label <l>` for an excluding label or `factory:tickets`, `author not trusted` for an author outside the trusted actors, plus the suffix; the helper `awaitedReason(issue, trusted)` gives it (FR-AWAITED-005, TC-020, TC-021). Nothing is written to GitHub for any of them.
3. `launches` carry `waiters: awaited.get(issue) ?? []`. `launchComment(l)` adds, when `l.waiters` is not empty, the sentence `Waiting for it: #A, #B.` before the queue sentence (FR-AWAITED-012). Other launches are unchanged.
4. A held awaited issue is not a candidate, so it takes no place and the rest goes under the ordinary order (TC-024). `--dry-run` runs the same walk and plan and skips only the actions at the end of `main` (FR-AWAITED-015).
5. The summary: the unreadable-walk case adds no line of its own except one line `awaited: #N not followed, <first line of the error>` per failed read, for the owner to see (TC-039); the pass exits 0.

### Errors, concurrency, compatibility

- A read that fails removes only what is reached through it; the pass goes on (FR-AWAITED-014). The state of the stopped issue itself keeps the #274 rules (unreadable = waiting).
- Overlapping passes: unchanged guard (recently-launched grace and runs in progress); a launched awaited issue is in `fresh.skipped` or in the factory on the next pass and holds a place (TC-048).
- The `ai-dev` stage agents and `lib.sh` are untouched: the launch is the existing dispatch.
- Behaviour change: an unlaunched issue that stopped issues wait for goes ahead of the request in focus and of higher priorities, but never against `factory-hold`, the request's priority, an open dependency or an untrusted author. Existing tests that pin the order or the `request #N comes first` reason for such an issue are updated by the tests stage only where they pinned the old order.

## Files to change

| File | Change |
|---|---|
| `core/bin/supervisor.mjs` | `awaitedIssues`, `awaitedReason`; `planQueue` (`awaited`, exempt predicate), `launchQueue` (`awaited`), `launchComment` (waiters); `main` (walk, readers, suffix, lines); header comment (FR-AWAITED-018) |
| `core/docs/WORKFLOW.md` | *Supervisor and repair* (FR-AWAITED-016) |
| `docs/OPERATING.md` | *Giving it work* (FR-AWAITED-017) |
| `docs/GLOSSARY.md` | **Awaited issue**: an issue never launched that an issue stopped in the factory waits for, directly or through a chain |
| `changelog.d/275.md` | `Step: minor`, `### Changes`, the sentence of FR-AWAITED-019 exactly (check with `tools/release.sh check`) |
| `tests/supervisor-awaited-issue.test.sh` | new: all cases below |
| `tests/supervisor-waiting-place.test.sh`, `tests/supervisor-priority.test.sh`, `tests/supervisor-focus-waits.test.sh`, `tests/supervisor.test.mjs` | update an expected value only where it pinned the old order for an issue a stopped issue waits for |

Manual follow-up: none.

## Test files per case

| Cases | File |
|---|---|
| TC-001..TC-043, TC-048, TC-049 | `tests/supervisor-awaited-issue.test.sh` (real `core/bin/supervisor.mjs` against a fake `gh` and `claude`, as in `tests/supervisor-waiting-place.test.sh`; the fake serves `issues/N/sub_issues`, `issues/N/dependencies/blocked_by`, `issues/N/parent`, `issues/N`; `FACTORY_MAX_ACTIVE` and `FACTORY_QUEUE_BY_REQUEST` per case; a failing read is a fake `gh` exit 1) |
| TC-044..TC-047 | `tests/supervisor-awaited-issue.test.sh` (file checks of `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, the header of `core/bin/supervisor.mjs`, `changelog.d/`) |

## Technical IDs

| ID | Description | Covers |
|---|---|---|
| TS-AWAITED-001 | `awaitedIssues`: the walk from stopped waiting issues through chains, split issues (open sub-issues only, the split issue is not awaited) and dependencies of awaited issues; issues in the factory pass the walk or end it; only `waitingOn` decisions start it; waiters sorted | FR-AWAITED-001, 002 |
| TS-AWAITED-002 | `planQueue`: awaited issues are exempt from the focus hold and the focus choice, keep the priority and dependency gates; held lines carry the waiters suffix, `awaitedReason` lists the silent exclusions | FR-AWAITED-003, 005, 006 |
| TS-AWAITED-003 | `launchQueue`: base bugs, awaited (priority then number), rest; the same with `FACTORY_QUEUE_BY_REQUEST=off`; queue line; no walk and no launch without a free place | FR-AWAITED-004, 007, 008, 009, 010, 011 |
| TS-AWAITED-004 | Launch comment names the waiters; the focus ignores in-factory issues that stopped issues wait for; later pass counts the launched issue and resumes the waiters when it closes | FR-AWAITED-012, 013 |
| TS-AWAITED-005 | Read failures: the failed branch is not followed, the pass exits 0; dry run prints the same lines and writes nothing | FR-AWAITED-014, 015 |
| TS-AWAITED-006 | Documentation, glossary, header comment, changelog fragment | FR-AWAITED-016..019 |

## Risks

- A wrong waiter list, or an issue launched that the owner would hold: bounded by the unchanged gates (`factory-hold`, priority, dependencies, trusted author), all applied before the order.
- A split issue is recognised by having sub-issues: a request used as a dependency also expands to its open sub-issues. Accepted: they are what the stopped issue needs.
- More API reads on a pass with stopped waiting issues; cached and limited to the walk.

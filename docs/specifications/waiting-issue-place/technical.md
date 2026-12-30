# An issue that waits for another issue frees its place: technical specification

Functional specification: [functional.md](functional.md). Issue #274 (part of #271). Change folder test cases: `TC-001`..`TC-037`.

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. `decide()` stops counting a waiting issue as busy and flags an ended wait; a new pure planner gives the free places to ended waits; `main()` counts, orders and prints.
- **Bash scripts, prompts, skills, evals, `install.sh`, templates, workflows**: not affected. The resumption itself (`relaunchIssue`: comment without the factory marker) is unchanged.
- **Persistence, migrations, API contract, components**: not affected. One component, no contract file. State is GitHub itself (comments, labels); nothing new is written, nothing is deleted. A wrong resume costs one run. No refactoring.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/GITHUB.md`, header comment of the supervisor, a changelog fragment.

## Design

### `decide`

In the branch `reason === 'base-bug' || reason === 'waiting-issue'` (no owner comment after the stop, already guaranteed above it):

- The issue waited for is not `CLOSED` (open, or `s.blockers[...]` missing because unreadable): `none('waiting for #N', false, { waitingOn })`. The only change is `busy: false` (was `true`), FR-WAITPLACE-001/002. A chain needs no special case: each issue is looked at alone.
- Closed: `counted(since, '#N is closed')` as today, and the returned decision gets `endedWait: N` when its action is `relaunch`. If `counted` returns a repair or a give-up (relaunches spent), nothing changes: no `endedWait`, today's place rules.

### `main`

1. Reading the state of the issue waited for: the `ghJson(['issue','view', N, ...])` call gets its own `try/catch`; on failure `blockers` stays empty, so the issue is a waiting one (FR failure flow, TC-004). The outer `catch` (whole issue unreadable, `busy: true`) is unchanged.
2. After `applyGlobalLimit`, the ended waits are `decisions.filter(d => d.action === 'relaunch' && d.endedWait != null)`. `applyGlobalLimit` leaves them alone (it skips decisions with `endedWait`); the planner below gives no place while `limited`. Their `busy` is set to `false` before `busy` is counted, so they are counted only once resumed.
3. `busy` and `free` are computed as today (`free = limited ? 0 : max(0, max - busy)`).
4. New pure exported `planEndedWaits({ eligible, free, max, limited, requestOf, requestLabels })` returns `{ resume, waiting }`. Order: the same key as `planUpdateRetries` (request priority must/should/could, none last, then the lowest number; focus not consulted). The ordering is shared in one helper used by both planners. `resume` is: all of `eligible` when `max === 0 && !limited` (FR-009); `[]` when `limited`; else the first `max(0, free)` (FR-004).
5. When `eligible` is not empty: `requestOf = lookupRequests()`; plan; `free = max(0, free - resume.length)`; `busy += resume.length`. A resumed decision stays `relaunch` with `busy: true`. An unplaced one becomes `{ action: 'none', busy: false, why: 'waiting for a place to resume after #N closed' }`, keeping `endedWait`; nothing is posted, so the stop and label stay and a later pass sees it again (FR-007/008). This runs before the update-retry plan, so the retries get only the places left; when an ended wait is unplaced `free` is 0 for them and for new issues (FR-005). With `max === 0`, `free` is 0 anyway.
6. `waitsForPerson`: a decision with `endedWait != null` returns "does not wait for a person" (the factory goes on with it when a place frees), so an unplaced ended wait does not move the request focus.
7. `runProbe` failure: a resumed ended wait is turned `none` by the existing relaunch rule; it also gets `busy: false` and `busy -= 1`, so the queue line counts only runs started.
8. Summary: decision lines already print `free`/`busy`, `waiting for #N` (the `why`) and the unplaced `why`. The queue line is `queue: ${busy} of ${max} in development` after the plan (resumed ones count, TC-009). `--dry-run` runs the same plan and skips only the actions at the end of `main`, so lines are identical (FR-012).
9. Unchanged: relaunch for usage limit, error, crash, repair, owner comment keep `busy: true`; the by-hand run does not go through the supervisor; owner stops are `busy: false`.

### Errors, concurrency, compatibility

- Unreadable waited-for state is treated as waiting (never resumed). No new marker, no shape change; `classify` untouched.
- Overlapping passes: unchanged guard (grace period after a relaunch comment, `started`).
- Behaviour change: a project with `FACTORY_MAX_ACTIVE=1` and a waiting issue now launches new work; that is the purpose. Existing tests that pin a waiting issue as `busy` are updated by the tests stage.

## Files to change

| File | Change |
|---|---|
| `core/bin/supervisor.mjs` | `decide` (`busy: false`, `endedWait`); `applyGlobalLimit`; `planEndedWaits` and shared ordering helper; `waitsForPerson`; `main` (blocker read, planning, probe); header comment (FR-017) |
| `core/docs/WORKFLOW.md` | *Supervisor and repair* (FR-013) |
| `docs/OPERATING.md` | `waiting-issue` and `base-bug` rows, `FACTORY_MAX_ACTIVE` text, remove entry "When the queue locks itself" in *Giving it work* (FR-014, 015) |
| `docs/GITHUB.md` | `FACTORY_MAX_ACTIVE` row (FR-016) |
| `changelog.d/274.md` | `Step: minor`, `### Changes`, the sentence of FR-018 exactly (check with `tools/release.sh check`) |
| `tests/supervisor-waiting-place.test.sh` | new: TC-001..TC-037 |
| `tests/supervisor.test.mjs`, `tests/supervisor-focus-waits.test.sh` and any existing test that pins a waiting issue as busy | update the expected value only where it pinned the old behaviour |

Manual follow-up: none.

## Test files per case

| Cases | File |
|---|---|
| TC-001..TC-031 | `tests/supervisor-waiting-place.test.sh` (real `core/bin/supervisor.mjs` against a fake `gh` and `claude`; `FACTORY_MAX_ACTIVE` per case) |
| TC-032..TC-037 | `tests/supervisor-waiting-place.test.sh` (file checks) |

## Technical IDs

| ID | Description | Covers |
|---|---|---|
| TS-WAITPLACE-001 | `decide`: waiting issue is `busy: false`, line `free` with `waiting for #N`; unreadable state is waiting; queue line does not count it | FR-WAITPLACE-001, 002, 003 |
| TS-WAITPLACE-002 | `endedWait` flag and `planEndedWaits`: places only, priority then number, focus ignored, `max 0` resumes all, none under the usage limit | FR-WAITPLACE-004, 006, 009 |
| TS-WAITPLACE-003 | `main` order: ended waits, then update retries, then new issues; unplaced ones write nothing and are listed; they do not move the focus | FR-WAITPLACE-005, 007, 008 |
| TS-WAITPLACE-004 | Resumed issue counts; a new wait stop frees it again; other relaunches and hand runs unchanged | FR-WAITPLACE-010, 011 |
| TS-WAITPLACE-005 | Dry run: same plan and lines, no write | FR-WAITPLACE-012 |
| TS-WAITPLACE-006 | Documentation, header comment, changelog fragment | FR-WAITPLACE-013..018 |

## Risks

- A waiting issue resumed later than before when places are taken: intended (rule 2).
- An ended wait whose relaunches are spent becomes a repair or give-up, outside the planner: it keeps today's place rules.

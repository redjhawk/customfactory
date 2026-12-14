# Supervisor queue priority: technical specification

Functional specification: [functional.md](functional.md). Issue #90 (part of #89).

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. See Design.
- **Bash scripts (`core/bin`, `install.sh`, `tools`)**: not affected. `factory supervise` passes `--dry-run` through already.
- **Workflow templates (`templates/`)**: not affected. The supervisor job runs the same command.
- **Prompts, skills**: not affected. They do not mention `priority:high`/`priority:low` (searched: only `core/bin/supervisor.mjs`, `core/docs/WORKFLOW.md`, `docs/OPERATING.md` and `tests/supervisor.test.mjs` do).
- **Persistence, migrations, API contract, components**: not affected. The supervisor keeps no data between passes; labels are read at each pass (FR-QUEUEPRIO-014). One component, no contract file. Nothing is hard to undo.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `CHANGELOG.md`.

## Design

All the rules are pure functions exported from `core/bin/supervisor.mjs`; `main()` only reads GitHub, calls them and prints.

### Priority of an issue's labels

`priorityOf(labels)` returns `{ state, rank }`:

- Priority labels are those starting with `priority:`.
- Two or more: `{ state: 'conflict', rank: null }`.
- One of `priority:must|should|could`: `{ state: 'must'|'should'|'could', rank: 0|1|2 }`.
- `priority:wont`: `{ state: 'wont', rank: null }`.
- None, or one that is none of the four (`priority:high`, `priority:low`, `priority:urgent`): `{ state: 'none', rank: null }`. A legacy label alone gives `none`; with another priority label it counts toward `conflict`.

The old `priority(labels)` is removed.

### Reasons (exported constants `WHY`)

`no priority`, `priority won't` (apostrophe), `conflicting priority labels`, `priority only applies to requests`, `label factory-hold`.

### Candidates: `launchCandidates(issues, trusted, rules)`

Keeps its signature and result. Change: `factory-hold` is no longer in the silent exclusion. After the trusted check, an issue with any label of `EXCLUDED_LABELS` other than `HOLD_LABEL`, or a `factory:*` label, is skipped silently as today (so an issue in the factory, a request and the other excluding labels stay unlisted); then an issue with `factory-hold` is pushed to `skipped` with `why: 'label factory-hold'` (FR-QUEUEPRIO-006). The existing `rules.skip` and `rules.require` follow. `HOLD_LABEL` stays in `EXCLUDED_LABELS` (it is exported, and used for the in-factory test); the check order lives in the loop.

### Gate by priority: `gateByPriority(candidates, requestOf, requestLabels)`

- `requestOf(number)`: the request number of an issue or `null` (existing `requestLookup`, parent or grandparent that is a `type:request`; a read failure gives `null`, FR failure flow).
- `requestLabels(requestNumber)`: the request's labels.
- Returns `{ candidates, excluded: [{number, why}], notes: [{number, why}], ranks: Map }`.
- For an issue with a request: `priorityOf(requestLabels(request))`; `must|should|could` stays a candidate and `ranks.set(number, rank)`; `none` → excluded `no priority`; `wont` → excluded `priority won't`; `conflict` → excluded `conflicting priority labels` (FR-QUEUEPRIO-001 to 004).
- For an issue with no request: stays a candidate, no entry in `ranks` (FR-QUEUEPRIO-012).
- Any issue (with or without a request) whose own labels contain a `priority:*` label gets a note `{ number, why: 'priority only applies to requests' }`; its own labels change neither gating nor rank (FR-QUEUEPRIO-005). The note is independent of the exclusion, so an excluded issue has a note line and one `not launched` line (TC-016).

### Plan: `planQueue({ candidates, requestOf, requestLabels, inFactory, blockers, byRequest })`

Composes, in this order, which fixes the precedence of reasons (FR-QUEUEPRIO-007): `gateByPriority`, then `unblocked(…, blockers)` on the remaining candidates, then `requestFocus` on the unblocked ones when `byRequest` is true. Returns `{ candidates, left: [{number, why}] sorted by number, notes, ranks, focus }`. `left` holds the gate exclusions, the blocked and the held (focus) issues; the caller adds the `skipped` of `launchCandidates` to `left`. Each issue is in `left` at most once by construction, since every step takes only the survivors of the previous one.

### Focus: `requestFocus(candidates, inFactory, requestOf, rankOfRequest)`

`rankOfRequest(requestNumber)` gives `0|1|2` or `null` (the request's `priorityOf(...).rank`). `inFactory`: numbers of open issues with the factory label and no `factory-hold`, as today.

- `started`: requests (via `requestOf`) of the `inFactory` issues whose `rankOfRequest` is not `null`. A `wont`, `none` or `conflict` request never counts (FR-QUEUEPRIO-010); its issue is neither stopped nor held, since the function only decides which candidates are ready.
- `waiting`: requests of the candidates (all have a valid rank after the gate).
- `focus` = the minimum by `(rank, number)` of `started` if not empty, else of `waiting`, else `null` (FR-QUEUEPRIO-008, 009, 010). Because only requests with a candidate compete when nothing is started, a request whose open use cases are all held or closed cannot be chosen.
- `ready`/`held` as today: candidates of no request or of the focus are ready; the others are held with `request #F comes first (this is #R's)`.
- Returns `{ ready, held, focus }`.

With `FACTORY_QUEUE_BY_REQUEST=off`, `main()` skips this step (`byRequest` false): gating, order and reasons stay (FR-QUEUEPRIO-013).

### Order: `launchQueue(candidates, ranking, order, ranks)`

`ranks` is the `Map` from `gateByPriority`. Sort key: `ranks.get(number) ?? 3` (loose issues after every request candidate), then `order.get(number)` (place in the request's sub-issue list, `Infinity` when absent), then the position in the agent's `ranking` (`Infinity` when absent), then `createdAt`, then number (FR-QUEUEPRIO-011, 012). The agent's output is only a tie-break after priority and place, so it cannot move a candidate across priorities. `order` is now the union of `subIssueOrder(repo, r)` over every request that has a candidate (not only the focus), because with the switch off several requests have candidates; issue numbers are unique, so one `Map` serves.

`rankPrompt` is unchanged.

### Queue line: `formatQueue(queue, ranks)`

Returns the candidates joined by `, ` as `#N (must)`, `#N (should)`, `#N (could)` by the rank, or bare `#N` without a rank (FR-QUEUEPRIO-015). The queue line becomes `queue: … ; order <formatQueue>` plus ` (by age)` when the agent failed and there is more than one candidate, as today.

### Notes in the summary

`main()` prints after the `not launched` lines one line per note: `#N\tnote\tpriority only applies to requests`. `launchCandidates` and `gateByPriority` share the reason texts through `WHY`, and the ranks through `PRIORITY_RANKS`. A note is not a `not launched` line, so FR-QUEUEPRIO-007 (one `not launched` line per issue) holds.

### Launch comment: `launchComment(l)`

Extracted from `launchIssue`, pure, returns the comment body. It no longer reads or quotes a priority label (FR-QUEUEPRIO-017). `launchIssue` posts it.

### `requestLookup(repo, open)`

Returns the function `requestOf` as today, with an added method `requestOf.labels(requestNumber)` that returns the request's labels from its existing cache (the `isRequest` cache; already read to decide the request). `main()` passes `requestOf` and `requestOf.labels` to `planQueue`, and `(r) => priorityOf(requestOf.labels(r)).rank` as `rankOfRequest`. The lookup now runs whenever a pass has a free place, in both modes, since gating needs it. Unreadable parent or request: `null` and `[]`, so the issue is a loose issue (TC-031).

### `main()` flow with a free place

1. `open = openIssues(repo)`; `listed = launchCandidates(open, trusted)`.
2. `requestOf = requestLookup(repo, open)`; `inFactory` as today.
3. `plan = planQueue(…)` with `blockers = blockersOf(repo, open)` and `byRequest = FACTORY_QUEUE_BY_REQUEST !== 'off'`.
4. `requestOrder` = union of `subIssueOrder` over the requests of `plan.candidates`.
5. `left = [...listed.skipped, ...plan.left]`, sorted by number.
6. The rest (probe, ranking agent, `launchQueue(plan.candidates, ranking?.order, requestOrder, plan.ranks)`, launches, summary) as today. `--dry-run` skips every write as today (probe, relaunch, launch); the queue line, the `not launched` lines and the notes are printed (FR-QUEUEPRIO-016). With no free place nothing is read or printed (TC-036).

A label change needs no state: each pass reads labels anew, and no write is made to an issue already in the factory (FR-QUEUEPRIO-014). A `wont` request is never written to (FR-QUEUEPRIO-003).

### Errors, concurrency, compatibility

- GitHub failure while reading a request: the issue is loose (above). Failure of `subIssueOrder`: empty `Map`, as today. Ranking failure: age order, as today.
- Passes are serialized by the workflow's concurrency group; the functions have no shared state.
- Behaviour change for owners: requests without a `priority:*` label launch nothing. The CHANGELOG entry says so; there is no migration, and the owner labels requests.

## Refactoring

Reason: the gate, focus and order must share one definition of a request's priority, and the old `priority()` read any issue's labels. Scope: `priority`, `launchQueue`, `requestFocus` and the launch comment inside `core/bin/supervisor.mjs` only; the new signatures above replace the old ones, and the old tests that use `priority:high`/`priority:low` are rewritten by the tests stage. Risk: low, the supervisor has offline tests and the dry run.

## Files to change

- `core/bin/supervisor.mjs`: `priorityOf`, `WHY`, `launchCandidates` (hold), `gateByPriority`, `planQueue`, `requestFocus`, `launchQueue`, `formatQueue`, `launchComment`, `requestLookup`, `main`; remove `priority()`; the header comment (line 23) no longer mentions `priority:high`/`priority:low`.
- `core/docs/WORKFLOW.md`: supervisor section (line 83 and the paragraph after it): the four labels, priority only on requests, order must > should > could then sub-issue order then ranking agent, request in focus and its stickiness, `wont`, conflicting labels, `factory-hold` for one use case, summary reasons.
- `docs/OPERATING.md`: same content, owner-facing (replaces the `priority:high`/`priority:low` line 13). The file is outside the paths the code stages may edit, so this edit is made outside them; the tests check only `core/docs/WORKFLOW.md`.
- `CHANGELOG.md` and `core/VERSION`: release `0.12.0` (minor, with upgrade notes: before 1.0.0 a minor version may need an action) above `## 0.11.2`, with the entry: MoSCoW labels, nothing without a priority launched, removal of `priority:high`/`priority:low`.
- `tests/supervisor.test.mjs`: the tests that use `priority:high`/`priority:low` (lines 241, 281, 288) are replaced by the unit tests below; the unit tests of `launchQueue` and `requestFocus` follow the new signatures.
- `tests/supervisor-priority.test.sh` (new): integration tests with a fake `gh` and `claude` on `PATH`, and the doc checks.

## Test files per test case

Integration tests run `node core/bin/supervisor.mjs` (a plain run is one pass; the test cases' `--once` means that, there is no flag) in a temporary directory with `FACTORY_MAX_ACTIVE` set, `GITHUB_REPOSITORY=o/r`, `FACTORY_TRUSTED_ACTORS=owner`, a fake `gh` and a fake `claude`. The fake `gh` answers from a fixture directory, logs every call (`argv`) to a file and fails the test on a write call it was not told to allow: `issue list` (both forms), `run list`, `api repos/o/r/issues/N/comments`, `.../parent`, `.../sub_issues`, `.../dependencies/blocked_by`, `.../issues/N`, `issue view N --json labels`; the writes are `issue comment`, `issue edit`, `issue close`, `label create`. The fake `claude` prints the probe nonce read from `.factory-probe` for the probe, and valid or invalid ranking JSON for the ranking. `--dry-run` runs need no `claude` answer to the probe.

| TC | File |
|---|---|
| TC-001 to TC-009, TC-012 to TC-017, TC-019 to TC-025, TC-027 to TC-032, TC-037 | `tests/supervisor.test.mjs` (unit, node --test) |
| TC-010, TC-011, TC-018, TC-026, TC-033 to TC-036, TC-041 | `tests/supervisor-priority.test.sh` (integration, fake `gh`/`claude`) |
| TC-038, TC-039, TC-040 | `tests/supervisor-priority.test.sh` (doc checks with `grep`, in the style of `tests/static.test.sh`; TC-038 searches `core/`, `docs/OPERATING.md`, `README.md`, `skills/`, `templates/`) |

Unit tests build fixtures with `planQueue`, `launchQueue`, `formatQueue`, `priorityOf`, `launchComment`, `launchCandidates` and stub `requestOf`/`requestLabels` maps; TC-031 stubs `requestOf` returning `null`.

## Technical IDs

- **TS-QUEUEPRIO-001** (`priorityOf`, `WHY`): FR-QUEUEPRIO-001, 002, 003, 004, 017.
- **TS-QUEUEPRIO-002** (`gateByPriority`, notes for non-request priority labels): FR-QUEUEPRIO-001, 002, 003, 004, 005, 012.
- **TS-QUEUEPRIO-003** (`launchCandidates` lists `factory-hold`): FR-QUEUEPRIO-006.
- **TS-QUEUEPRIO-004** (`planQueue`, one `not launched` line per issue and the precedence): FR-QUEUEPRIO-007, 013.
- **TS-QUEUEPRIO-005** (`requestFocus` by priority, sticky focus, never-in-focus requests): FR-QUEUEPRIO-008, 009, 010.
- **TS-QUEUEPRIO-006** (`launchQueue`, union of sub-issue orders): FR-QUEUEPRIO-011, 012, 013.
- **TS-QUEUEPRIO-007** (`formatQueue`, notes and `main()` summary, dry run): FR-QUEUEPRIO-015, 016, 014.
- **TS-QUEUEPRIO-008** (`launchComment`, removal of `priority:high`/`priority:low` from code): FR-QUEUEPRIO-017.
- **TS-QUEUEPRIO-009** (no write to issues already in the factory or to a `wont` request; labels read each pass): FR-QUEUEPRIO-003, 014.
- **TS-QUEUEPRIO-010** (documentation, changelog): FR-QUEUEPRIO-018.

## Issue #133: `docs/OPERATING.md` (FR-QUEUEPRIO-018, FR-QUEUEPRIO-019, UC-QUEUEPRIO-008)

Documentation and test only. This section supersedes the line "the file is outside the paths the code stages may edit" in Files to change: `docs/*.md` is in the code stages' paths, so the page is edited by the implementation stage.

### Tiers

- **Documentation**: affected. `docs/OPERATING.md`: the bullet **Order** (the line that starts `- **Order**`, line 16 at the time of writing; the issue calls it line 13, the page has since gained lines) is replaced by the owner-facing version of the supervisor section of `core/docs/WORKFLOW.md`. No other bullet changes. The page has no `priority:high` or `priority:low` today; the new text must not add them.
- **Tests**: affected, `tests/supervisor-priority.test.sh`.
- **Supervisor, bash scripts, templates, prompts, skills, persistence, migrations, API contract, components**: not affected. One component, no behaviour change, nothing hard to undo.

### Content of the replaced bullet

Plain owner language, straight apostrophe in `priority won't`, in this order:

1. Four labels `priority:must`, `priority:should`, `priority:could`, `priority:wont`, set only on requests; use cases inherit them (a label on a use case is ignored, and the summary says `priority only applies to requests`).
2. A request with no priority (`priority:must|should|could` absent) has none of its use cases launched (`no priority`).
3. Queue order: `must`, then `should`, then `could`; within a priority, place in the request's sub-issue list, then the ranking agent (blocking bugs, dependencies, size, age). The existing sentences on the ranking agent and on dependencies stay.
4. The request in focus: one request at a time (when `FACTORY_QUEUE_BY_REQUEST` is not `off`) is in focus; it keeps the focus while it has an issue in the factory, so a later `must` request does not take it over.
5. `priority:wont`: the request stays open, nothing of it is launched (`priority won't`).
6. Two or more priority labels: nothing launched (`conflicting priority labels`).
7. `factory-hold` sets one use case aside; the rest of its request goes on.
8. The four summary reasons by their literal text.

The AI-request bullet (line 15) already gives its own order rules and stays as is. The text must agree with the supervisor section of `core/docs/WORKFLOW.md` (same labels, reasons and rules); read it when writing, and change WORKFLOW.md only if it contradicts the supervisor (it should not).

### Tests: `tests/supervisor-priority.test.sh`

- TC-038 (line 493): add `docs/OPERATING.md` to the `grep -rnE` file list (`core README.md skills templates docs/OPERATING.md`); update its comment (lines 489-490, which say the page is outside the code stages) and the `expect` label to name the page.
- New checks after TC-039, each over `docs/OPERATING.md` read by `grep` on the file; a missing file reports `not found`:
  - TC-001: the four literal labels; a line matches `must.*should.*could`.
  - TC-002: `only on requests|only to requests|only applies to requests`, an `inherit` word, and `no priority`.
  - TC-003: `sub-issue`, `in focus`, and a sentence on the request keeping the focus (`keeps` near `focus`).
  - TC-004: `priority won't`, `conflicting priority labels`, `factory-hold`; `priority:wont` with `stays open` (or `remains open`) on the same bullet.
  - TC-005: the four reasons, straight apostrophe only.
  - TC-006: TC-038 above covers it; a planted `priority:high` in the page fails it.
  - TC-007: run `doc_problems` on the page text; it must print nothing.
- TC-008 already exists in `tests/static.test.sh` and `tests/ai-requests.test.sh` and needs no edit; it must keep passing. The numbers TC-001 to TC-007 are the change's test case IDs; the test script's messages name them with the `#133` prefix, since the script already uses `TC-0xx` of #90.

### Technical IDs

- **TS-QUEUEPRIO-011** (`docs/OPERATING.md` priority text): FR-QUEUEPRIO-018, FR-QUEUEPRIO-019. Tests: TC-001 to TC-005, TC-007 (new checks), TC-006 (TC-038 search extended), TC-008 (existing).

### Files to change

- `docs/OPERATING.md`
- `tests/supervisor-priority.test.sh`
- `CHANGELOG.md`: none needed beyond the #90 entry (the release note already says the owner labels requests); leave it as is.

### Risk

Low. A text and test change; the only failure mode is a literal the checks require but the text lacks, which the new checks catch.

## Manual follow-ups

- Owners label their open requests with a priority after upgrading; until then the supervisor launches no use case. Say so in the release notes when the release is cut.
- Existing repositories may carry `priority:high`/`priority:low` labels on GitHub; they are inert and the owner may delete them. No change to `templates/` needed (it does not create them).

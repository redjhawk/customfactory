# One more try after an update: technical specification

Functional specification: [functional.md](functional.md). Issue #251 (part of #250). Change folder test cases: `TC-001`..`TC-035`.

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. `decide()` gets an `update-retry` decision, a new pure planner takes the places, `main()` posts the comment, dispatches and prints the lines.
- **Bash scripts (`core/bin/lib.sh`)**: affected, one line. `stop_marker` records the installed factory version in every stop marker, so a `merge-conflict` stop (and any later stop) carries the version of its stop.
- **Prompts, skills, evals, `install.sh`, templates, workflows**: not affected. The supervisor already dispatches the factory workflow with an `issue` input (`launchIssue`); an update retry uses the same dispatch.
- **Persistence, migrations, API contract, components**: not affected. One component, no contract file. State is GitHub itself (issue comments with machine-readable markers). Nothing is deleted or hard to undo: a wrong retry costs one run, which the owner can cancel or hold with `factory-hold`. No refactoring.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `core/docs/UPDATING.md`, a changelog fragment.

## Design

### The installed version

`installedVersion()` reads `VERSION` next to the scripts (`join(dirname(fileURLToPath(import.meta.url)), '..', 'VERSION')`, the way `limitRows` reads `limits.tsv`): in a project it is `.factory/core/VERSION` of the checkout of the base branch the supervisor runs on. The environment variable `FACTORY_VERSION_FILE`, when set, names another file (used by the tests; `core/docs/WORKFLOW.md` names it as such, since `tests/static.test.sh` requires every setting the code reads to be documented). `parseVersion(text)` accepts only `^\d+\.\d+\.\d+$` after trim and returns `[major, minor, patch]` or `null`; a missing file, empty text or any other text is `null` (unreadable). `compareVersions(a, b)` compares the three numbers one by one (`1.10.0` is newer than `1.9.0`). Both are exported.

### The version of a stop

- `stop_marker` (lib.sh) adds `version` (the content of `$FACTORY_BIN/../VERSION`, whitespace removed; omitted when unreadable) to the JSON of every `factory-stop` marker; the fields of the extra object passed to it come after and win. The marker of a run that stops is written by the run, under the version it runs with, which is the installed one.
- `giveUp()` adds `version` (the installed version, when readable) to its `factory-supervisor` marker `{action:'give-up', ...}`.
- Markers without `version` (all those written before this change) or with a version that does not parse give an **unknown** version: FR-UPDRETRY-014. This is the case of the stops that exist today; they wait for the owner as before, and the summary says so.

### Decision (`decide`)

The snapshot gets `installed` (the parsed or raw text; `null` when unreadable). Changes, in order of the existing flow:

1. **Marker kinds.** Two new supervisor markers: `{action:'update-retry', from, to, progress}` (comment posted before the dispatch) and `{action:'update-retry-failed', to}` (posted when the dispatch is refused). `sups` excludes `update-retry-failed`; each `update-retry` followed by an `update-retry-failed` for the same `to` is dropped (it never started: FR-UPDRETRY-016). `lastUp` is the last remaining `update-retry` event.
2. **Waiting for the run.** `started` also includes `update-retry`, so within the grace period after the comment the issue is `busy` ("update retried, waiting for the run to start"), exactly like a launch. After the grace period with no run, the existing "no run started" path (`not-started`, counted relaunch) applies.
3. **Give-up.** The line `lastSup.marker.action === 'give-up'` (with no owner comment after it) now calls `updateTry(lastSup.marker.version, lastSup.marker.progress, lastSup.at)` instead of returning `none` directly.
4. **`merge-conflict`.** After the owner-comment check at `if (owner && owner.at > since)`, a stop with `reason === 'merge-conflict'` calls `updateTry(m.version, progress, since)`; every other reason keeps its path (`needs the owner (...)`). A one-way repair waiting for its merge, questions, a one-way door, sensitive files, a run cancelled by hand and all other `none`/needs-the-owner results are untouched (FR-UPDRETRY-006; they never reach `updateTry`).
5. **`updateTry(version, progress, stopAt)`** returns, in this order:
   - `none('gave up, waiting for the owner' / 'needs the owner (merge-conflict)', false)` (today's text) when `s.installed` is unreadable (`null`); the summary line for this is printed by `main`.
   - `none('the factory version at its stop is unknown, waiting for the owner', false, { versionUnknown: true })` when `parseVersion(version)` is `null` (`main` prints the dedicated summary line for the decisions flagged `versionUnknown`).
   - today's `none` when `compareVersions(installed, version) <= 0` (equal, or a downgrade: FR-005) or when a remaining `update-retry` event with `to === installed` exists after `stopAt` (FR-003; also covers a retry whose run is gone).
   - otherwise `{ action: 'update-retry', reason: 'update', from: version, to: installed, progress, busy: false, why: 'the factory went from <from> to <to>' }`.
   The hold label is already refused at the top of `decide` (`factory-hold`, FR-007); closed issues are not listed (`openIssues`).
6. **Fresh start (FR-008).** `sinceOwner(e)` also requires `!(lastUp && lastUp.at > e.at)`: relaunches and repairs before the last update retry do not count, as for an owner comment. The new try's crash is then relaunched after `backoffMinutes` with `tries = 0` (TC-015) and a failed gate is repaired.
7. Comparing at "stop" time: the new try's own stop or give-up carries the installed version, which equals `to`, so it is never newer than the installed one until another update (FR-004).

The decision does not take places: `busy` is `false` for an eligible issue, and `main` decides.

### Places and order (`planUpdateRetries`)

New pure exported function `planUpdateRetries({ eligible, free, requestOf, requestLabels })`:

- `eligible`: decisions with `action === 'update-retry'` (issue, from, to, progress, labels).
- Sort key per issue: the rank of its request's priority (`priorityOf(requestLabels(requestOf(n))).rank`: must 0, should 1, could 2), then issues without rank (no request, or a request with no, `wont` or conflicting priority) after them, then issue number. The focus is not consulted (FR-011).
- Returns `{ resume: first `free` issues in that order, waiting: the others }`.

`main()`:

1. Computes `decisions` as today, `busy`, `limited` and `free = limited ? 0 : max(0, max - busy)`.
2. When `eligible` is not empty: builds `requestOf = requestLookup(repo, open)` (reused later for the queue when `free > 0`), calls `planUpdateRetries`, sets `free -= resume.length`. A resumed decision becomes busy (`busy: true`) for the rest of the pass; a waiting one becomes `none` with `why: 'waiting for a place to try again after the update from A to B'` and `busy: false`. They stay eligible next pass because nothing was posted (FR-012).
3. The probe runs once per pass (`runProbe`): first when a relaunch, repair or resumed update retry exists, otherwise after the queue is planned when there are candidates or an open infra issue, as today. A failed probe turns the resumed decisions into `none` (`probe: ...; <why>`, `busy: false`), like relaunches, posts nothing and launches no new issue; each of them is counted out again (`busy -= 1`) and gives its place back as in step 4 (`releasePlace`; no launch follows a failed probe anyway), so `queue: N of M in development` counts only the runs started (TC-029).
4. The update retries act (step 6) before the new-issue queue is planned (step 5); a refused dispatch sets `d.failed`, `busy: false` and `busy -= 1`, so `queue: N of M in development` counts only the runs started (TC-029, FR-009, FR-016). Its place goes back to the new-issue queue (`free += 1`) only when no update retry is waiting for a place (`retries.waiting` empty); otherwise it stays unused in this pass and a waiting retry takes it on the next pass (FR-010: no new issue while an eligible retry has no place).
5. The new-issue queue runs only when `free > 0` after steps 2 and 4, as today. Because the update retries take places first, no new issue is launched while an eligible issue has no place (FR-010); with places left over, new issues take them (TC-019). Usage-limit pause (`limited`) keeps `free = 0`: no retry and no launch, the issues stay eligible. The relaunches, repairs, give-ups and launches act after it, as today.
6. Acting on update retries (not in `--dry-run`): for each resumed decision, `updateRetryIssue(repo, d)` posts the comment, then dispatches the workflow, as `launchIssue` does: `gh issue comment <n> --body-file -` with `FACTORY_MARKER`, `<!-- factory-supervisor {"action":"update-retry","from":"1.4.0","to":"1.6.0","progress":"merge/1"} -->` and the text "The agent factory went from 1.4.0 to 1.6.0 and tries once more: the supervisor resumes the factory at stage `merge`, round 1." (names both versions and "tries once more": FR-002), then `gh workflow run <WORKFLOW> --ref <BASE> -f issue=<n>`. The comment carries `FACTORY_MARKER`, so the factory workflow ignores it and only the dispatch starts a run. On a refused dispatch it returns the first error line and posts the second comment `{action:'update-retry-failed', to}` (with the marker) so the next pass sees the issue eligible again (FR-016). The `factory:needs-human` label is left to the resumed run, which sets its own stage label (`set_stage_label`).
7. A resumed run starts at the stage where it stopped, because the work branch state (`state.json`) of the issue holds stage and round; the dispatch of an issue with a state resumes it, as `factory run <issue>` does by hand. (Checked by the tests as: the dispatch is for the issue; no stage argument is passed.)

### Summary lines (FR-013, 014, 015, 017)

Added to `lines`, after the decisions lines and before the queue's, identical in dry-run (only the actions are skipped):

- `#213 tried again after the update from 1.4.0 to 1.6.0` for each resumed issue, also in `--dry-run` (it is the plan); when the dispatch failed: `#213 update retry failed to start: <error>` instead (FR-016; the issue then still appears next pass).
- `#11 waiting for a place to try again after the update from 1.4.0 to 1.6.0` per waiting issue.
- `#213 the factory version at its stop is unknown, waiting for the owner` per issue whose version is unknown (the same text is the `why` of its decision line; one dedicated line is printed with the number first, so it reads like the others).
- `update retries: the installed version is unreadable` once, when `installed` is `null` (printed on every pass while it lasts; other work goes on).

The existing tab-separated decision lines are kept; they print `update-retry` as the action for the eligible issues before the resumption is planned and `none` for waiting ones, which is what the summary shows.

### Validation, errors, concurrency, compatibility

- Versions are parsed with an anchored numeric pattern before any comparison or use in a comment; marker JSON comes only from comments of trusted authors (`classify`), as for every marker.
- Concurrency: two overlapping supervisor passes could both comment; the existing grace check (`started` within 15 minutes) and the workflow's issue concurrency group already limit that for launches, and the same applies here. No lock is added.
- Compatibility: old comments without `version` are unknown, so nothing is resumed for them; no existing marker changes shape (new fields and two new actions only). `classify` ignores unknown fields. Existing decisions, summary lines and tests are unchanged for every issue that is not an update-retry case.
- A hand-made `update-retry` comment by a non-trusted author is `other`, ignored.

## Files to change

| File | Change |
|---|---|
| `core/bin/supervisor.mjs` | `parseVersion`, `compareVersions`, `installedVersion`; `decide` (markers, `started`, give-up and `merge-conflict` paths, `sinceOwner`); `planUpdateRetries`; `giveUp` marker `version`; `updateRetryIssue`; `main` (places, probe, actions, lines) |
| `core/bin/lib.sh` | `stop_marker`: `version` in the marker |
| `core/docs/WORKFLOW.md` | section *Supervisor and repair*: FR-018 |
| `docs/OPERATING.md` | FR-019 (sections *When it stops* and *The supervisor*) |
| `core/docs/UPDATING.md` | FR-020 |
| `changelog.d/251.md` | FR-021, the sentence exactly; `Step: minor`, `### Changes` (check with `tools/release.sh check`) |
| `tests/supervisor.test.mjs` | unit cases |
| `tests/update-retry.test.sh` | new: integration and doc cases |

Manual follow-up: none. (The version of the stops that exist today is unknown, so #213 and #214 themselves still need an owner comment once; new stops after this release carry the version.)

## Test files per case

| Cases | File |
|---|---|
| TC-001, 002, 004, 006, 008, 010, 012, 014, 015, 017..021, 024, 026, 029 | `tests/supervisor.test.mjs` (`decide`, `planUpdateRetries`, `compareVersions`; GitHub and the clock are the only fakes) |
| TC-003, 005, 007, 009, 011, 013, 016, 022, 023, 025, 027, 028, 030, 031 | `tests/update-retry.test.sh`: real `core/bin/supervisor.mjs` against a fake `gh` on the PATH that holds issues, comments, runs, labels and logs every call; `FACTORY_VERSION_FILE` points at the installed version; `FACTORY_MAX_ACTIVE` set per case |
| TC-032..TC-035 | `tests/update-retry.test.sh` (text checks of the files by their headings and sentences) |

## Technical IDs

| ID | Description | Covers |
|---|---|---|
| TS-UPDRETRY-001 | `parseVersion`, `compareVersions`, `installedVersion` (numeric compare; unreadable is `null`; `FACTORY_VERSION_FILE`) | FR-UPDRETRY-005, 015 |
| TS-UPDRETRY-002 | Version of a stop: `version` in `stop_marker` and in the give-up marker; absent or malformed is unknown | FR-UPDRETRY-014 |
| TS-UPDRETRY-003 | `decide`: `update-retry` action for a give-up or `merge-conflict` stop, version newer, once per installed version, no owner comment, no hold; every other stop unchanged | FR-UPDRETRY-001, 003, 004, 005, 006, 007 |
| TS-UPDRETRY-004 | Fresh start: `sinceOwner` ignores relaunches and repairs before the last `update-retry`; `started` includes it; `update-retry-failed` cancels it | FR-UPDRETRY-008, 016 |
| TS-UPDRETRY-005 | `planUpdateRetries`: free places, request priority then number, focus ignored; takes places before new issues; leftovers stay eligible | FR-UPDRETRY-009, 010, 011, 012 |
| TS-UPDRETRY-006 | `updateRetryIssue`: comment naming both versions, then dispatch; refusal reported and cancelled by a marker | FR-UPDRETRY-002, 016 |
| TS-UPDRETRY-007 | Summary lines, equal in `--dry-run`, which acts on nothing | FR-UPDRETRY-013, 014, 015, 017 |
| TS-UPDRETRY-008 | Documentation and changelog fragment | FR-UPDRETRY-018, 019, 020, 021 |

## Risks

- Existing stops carry no version: the feature works for stops made after this release only. This follows decision rule 8 and is stated in the follow-up above.
- A new try that fails to cure the stop costs one run per installed version per issue; bounded by decision rule 4.
- `merge-conflict` stops of runs started before the update and finished after it record the older or newer version of the checkout they ran on; either way the comparison is against the version in the marker.

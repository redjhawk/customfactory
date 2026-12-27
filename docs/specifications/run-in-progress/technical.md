# Technical specification: run in progress is busy, a run cancelled before any step never ran

Functional specification: `functional.md` (FR-RUNBUSY-001..009). Test cases: `docs/changes/2026-12-26-1744-issue-232-231-treat-an-issue-with-a-run-in-progre/testcases.md`.

## Tiers

- **Supervisor (node, `core/bin/supervisor.mjs`)**: affected. Only `relevantRuns` changes. `decide()` already returns `a run is queued or in progress` (busy) when any run it receives is not completed (line 132), and the queue count and `--dry-run` use the same `decide()` path, so they need no change.
- **Bash scripts, stage prompts, skills, installer**: not affected (no behaviour outside the supervisor's run reading).
- **Documentation**: `core/docs/WORKFLOW.md` and a changelog fragment.
- **API contract, persistence, migrations**: not affected (no stored state; the supervisor reads GitHub on each pass). No data at risk, nothing to roll back beyond reverting the commit.

## Design

Cause: `relevantRuns` walks the runs newest first and stops at the first cancelled run with a job. A newer run cancelled while waiting in the concurrency group has a job with no steps, so the walk stops there and an older in-progress run is never returned.

New `relevantRuns(repo, runs, timeLimit)`:

1. Sort runs newest first (unchanged).
2. Every run whose `status !== 'completed'` goes to the result, wherever it is in the order (FR-RUNBUSY-001). No `gh run view` call is needed for them.
3. Then walk the completed runs newest first and return the first that counts as run, and stop:
   - conclusion other than `cancelled`: counts (as today);
   - `cancelled`: read `gh run view <id> --json jobs`. It counts when some job has a non-empty `steps` array; its `jobMinutes` and `jobLimitMinutes` are then set as today (FR-RUNBUSY-004, time-limit rules unchanged). With no jobs, or jobs with an empty `steps` list, it is skipped (FR-RUNBUSY-002, FR-RUNBUSY-003).
   - the jobs request fails or `jobs`/`steps` is absent or not an array: the run counts as run (FR-RUNBUSY-007), with `jobMinutes` from `jobMinutes(jobs)` if jobs are readable, else undefined (handled as cancelled by hand, FR-TIMELIMIT-007). The `gh` failure is caught inside `relevantRuns` for this call so the pass does not crash.
4. If no completed run counts, only the unfinished runs are returned (possibly none): the issue is handled as one with no run (empty state).

Small helper `ranSteps(jobs)`: true when some job has `Array.isArray(steps) && steps.length > 0`; `undefined` (unknown) when `jobs` is not an array or no job carries a `steps` array, so the caller counts the run. Skipped only when the jobs are readable and all `steps` are empty arrays, or there is no job.

Order of results: unfinished runs first or in creation order does not matter to `decide()` (it only tests `some(status !== 'completed')`); keep newest first among them, followed by the counted completed run.

FR-RUNBUSY-005 follows with no code: an owner comment whose runs were all skipped gives `decide()` no run, so the existing "owner comment started no run" relaunch applies once (a new queued run then makes the second pass busy). FR-RUNBUSY-006 and FR-RUNBUSY-008 follow from `decide()` and the queue count using `relevantRuns` output for both real and dry-run passes.

Concurrency/ordering: one `gh run view` per cancelled completed run until the first counted run, as today. Errors: `gh` failure on a jobs request is not fatal (point 3).

## Files to change

- `core/bin/supervisor.mjs`: `relevantRuns`, new `ranSteps` helper; update the comment above `relevantRuns`.
- `core/docs/WORKFLOW.md`: section *Supervisor and repair* (the *Supervisor* part): a run cancelled before its job ran any step counts as never run; an issue with a run in progress is in development whatever newer runs were cancelled.
- `changelog.d/<name>.md`: fragment with the exact sentence of FR-RUNBUSY-009 (check an existing fragment for the format).
- `tests/supervisor.test.mjs`, `tests/run-in-progress-docs.test.sh`: tests.

## Test files per test case

| TC | File |
|---|---|
| TC-001..TC-014, TC-017 | `tests/supervisor.test.mjs` (fake `gh` serving runs, jobs with steps; real supervisor, as the file already does) |
| TC-015, TC-016 | `tests/run-in-progress-docs.test.sh` |

## Technical IDs

- **TS-RUNBUSY-001** (FR-RUNBUSY-001, 006, 008): `relevantRuns` returns every unfinished run regardless of newer completed runs; queue count and dry-run use it unchanged.
- **TS-RUNBUSY-002** (FR-RUNBUSY-002, 003, 005): a cancelled completed run with no job or only jobs without steps is skipped; the walk goes on to the latest run that counts.
- **TS-RUNBUSY-003** (FR-RUNBUSY-004): a cancelled run with steps keeps `jobMinutes` and `jobLimitMinutes`, so `decide()` is unchanged for cut-by-limit and by-hand.
- **TS-RUNBUSY-004** (FR-RUNBUSY-007): unreadable jobs or steps count as run; the `gh` error is caught.
- **TS-RUNBUSY-005** (FR-RUNBUSY-009): documentation and changelog fragment.

## Refactoring

None.

## Manual follow-ups

None.

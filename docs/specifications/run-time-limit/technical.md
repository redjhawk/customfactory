# A run cut by its time limit is retried like a crash: technical specification

Functional specification: [functional.md](functional.md). Issue #207 (part of #206). Change folder test cases: `TC-001`..`TC-021`.

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. See Design.
- **Bash scripts (`core/bin`, `install.sh`, `tools`)**: not affected. `factory supervise` already passes `--dry-run` through.
- **Workflow templates (`templates/`, `.github/`)**: not affected. `timeout-minutes: 240` stays; the supervisor only reads it.
- **Prompts, skills, evals**: not affected (searched: `last run cancelled` appears only in `core/bin/supervisor.mjs` and in specifications).
- **Persistence, migrations, API contract, components**: not affected. The supervisor keeps no state between passes; one component, no contract file. Nothing is hard to undo; no refactoring.
- **Documentation**: `core/docs/WORKFLOW.md` (section *Supervisor and repair*), a changelog fragment.

## Design

### Facts the decision needs (pure input)

Each run in the snapshot's `runs[]` gets two optional fields, set by `main()` and read only by `decide`:

- `jobMinutes`: number, how long the run's job ran (minutes, fractional allowed); absent when it cannot be known.
- `jobLimitMinutes`: number, the job time limit (`timeout-minutes` of the factory workflow); absent when it cannot be known.

### `decide(s)` (`core/bin/supervisor.mjs`, the "stop to act on" block)

Replace the line `if (!['failure','timed_out'].includes(lastRun.conclusion)) return none('last run ... no stop')` by:

- `failure`, `timed_out`: crash, as today.
- `cancelled`: `cutByLimit(lastRun)` is true when `Number.isFinite(jobMinutes) && Number.isFinite(jobLimitMinutes) && jobMinutes >= jobLimitMinutes` (inclusive, FR-006 boundary). When true, fall into the crash branch unchanged (`reason = 'crash'`, `since = updatedAt`, `m = { stage }`): the waits (15/30/45 from the run's end), `tries`, the repair after 3 counted relaunches, and the `retry N of 3 after …` text all come from the existing code (FR-001, FR-002). When false, including any missing or non-finite field (FR-007), return `none('cancelled by hand, waiting for the owner', false)` (FR-003).
- any other conclusion (`success`, `neutral`, …): returns `none(\`last run ${conclusion}, no stop\`, false)` as today. FR-004 is about the cancelled text only: the string `last run cancelled, no stop` can no longer be produced, since every `cancelled` run takes one of the two branches above.

Order is unchanged, so a stop marker newer than the run (`stop.at >= lastRun.at`) goes to the `else if (stop)` branch and decides whatever the duration (FR-005); an owner comment after the run is handled earlier (TC-012). A run cancelled while queued never reaches `decide` as the last run (see `relevantRuns`), so FR-006 holds. A cancelled-by-hand run has `busy: false`, so `freeSlots` does not count it (TC-007).

`decide`'s JSDoc lists the two new run fields.

### Reading the facts (`main()` path)

- `relevantRuns(repo, runs, timeLimit)` already calls `gh run view <id> --json jobs` for each completed cancelled run. Reuse that single call: when the run has jobs, set `jobMinutes` on the returned run to the longest `(completedAt - startedAt)` over its jobs in minutes (a job with a missing or unparsable timestamp, a time not after the epoch such as gh's unset `0001-01-01T00:00:00Z`, or an end before its start is skipped; no usable job leaves `jobMinutes` unset), and `jobLimitMinutes = timeLimit()` (unset when null). `timeLimit` is the per-pass reader that `jobTimeLimit(repo)` returns. A pure helper `jobMinutes(jobs)` is exported for the unit tests. Runs of other conclusions get no fields and cost no extra call.
- `jobTimeLimit(repo)`: reads the factory workflow on the base branch once per pass, lazily and only when a cancelled run needs it: `gh api repos/<repo>/contents/.github/workflows/<WORKFLOW>?ref=<BASE> -H 'Accept: application/vnd.github.raw'`. A pure helper `parseTimeLimit(text)` returns the `timeout-minutes:` value as a number (a plain integer on its own line, indented, outside comments), else `null`. A read failure, a missing file or no value gives `null`, cached for the pass, so the run is treated as cancelled by hand (FR-007) and the pass goes on. A multi-job workflow takes the largest value found.
- The limit comes from the workflow file, not a constant, so a project that changes `timeout-minutes` stays correct; the GitHub API reports no per-job limit.

### Output and dry run

The decision line `#N\t<action>\t<busy|free>\t<reason>\t<why>` is unchanged; only `why` differs. `--dry-run` runs the same `decide` and skips the writes (existing loop), so FR-008 needs no code. The extra reads (`gh run view`, `gh api …contents`) are read-only.

### Concurrency, errors, compatibility

- Two passes cannot double-relaunch: the existing grace rule (`relaunched, waiting for the run to start`) applies to the cut run like any crash (TC-014).
- API failures on the new read degrade to "cancelled by hand" and never throw; the existing `gh run view` call keeps its current failure behaviour.
- Behaviour change for existing projects: a cancelled run shorter than the limit was `last run cancelled, no stop` and is now `cancelled by hand, waiting for the owner`; both `none`/free. Change `Step: minor`.

## Files to change

| File | Change |
|---|---|
| `core/bin/supervisor.mjs` | `decide` branch, `jobMinutes`, `parseTimeLimit`, `jobTimeLimit`, `relevantRuns` fields, JSDoc |
| `core/docs/WORKFLOW.md` | *Supervisor and repair*: a run ended by the job's time limit (reported by GitHub as cancelled) is resumed like a crash; a run cancelled by hand is never relaunched and shows `cancelled by hand, waiting for the owner` |
| `changelog.d/207.md` | `Step: minor`, `### Changes`: "The supervisor retries a factory run cut by its job's time limit like a crash, instead of leaving the queue stuck; a run cancelled by hand says so in the summary." |
| `tests/supervisor.test.mjs` | unit cases; the existing cancelled case now expects `cancelled by hand, waiting for the owner` unless its run carries `jobMinutes >= jobLimitMinutes` |
| `tests/run-time-limit.test.sh` | integration and doc cases against the fake `gh` (new file; `run view` returns jobs with `startedAt`/`completedAt`, `api …contents` returns a workflow with `timeout-minutes: 240`) |

## Tests per test case

| TC | File |
|---|---|
| TC-001..TC-013 | `tests/supervisor.test.mjs` (`decide(snapshot(...))`; TC-004 also `jobMinutes`, `parseTimeLimit` helpers) |
| TC-007 | `tests/supervisor.test.mjs` (`freeSlots`) |
| TC-014..TC-019 | `tests/run-time-limit.test.sh` (`pass`, `pass --dry-run`) |
| TC-016 | `tests/run-time-limit.test.sh` (fake `gh` without job times, or failing contents read) |
| TC-020 | `tests/run-time-limit.test.sh` (greps `core/docs/WORKFLOW.md`, `changelog.d/*.md`) |
| TC-021 | `tests/run-time-limit.test.sh` (greps `core/`, and the passes' stdout) |

## Technical requirements

- **TS-TIMELIMIT-001** (FR-TIMELIMIT-001, 002, 004): `decide` treats a `cancelled` last run with `jobMinutes >= jobLimitMinutes` as the crash branch; no `last run cancelled, no stop` text remains.
- **TS-TIMELIMIT-002** (FR-TIMELIMIT-003, 007): any other `cancelled` last run, including missing or non-finite `jobMinutes` or `jobLimitMinutes`, returns `none('cancelled by hand, waiting for the owner', false)`.
- **TS-TIMELIMIT-003** (FR-TIMELIMIT-005, 006): the branch sits where the crash check is today, after the stop-marker, owner-comment and grace rules; `relevantRuns` still drops runs cancelled before any job.
- **TS-TIMELIMIT-004** (FR-TIMELIMIT-001, 007): `relevantRuns` sets `jobMinutes` from the jobs' timestamps and `jobLimitMinutes` from `parseTimeLimit` of the base branch's workflow file, read once per pass; failures give no value.
- **TS-TIMELIMIT-005** (FR-TIMELIMIT-008): no write path is added; the dry run shares `decide`.
- **TS-TIMELIMIT-006** (FR-TIMELIMIT-009): WORKFLOW.md section and changelog fragment as in the table.

## Manual follow-ups

None. The change stays inside the paths the code stages may edit.

# UC-RUNSUMMARY-001: Read the stage table on the summary page of a run

**Covers:** FR-RUNSUMMARY-001, FR-RUNSUMMARY-002, FR-RUNSUMMARY-003, FR-RUNSUMMARY-004, FR-RUNSUMMARY-005, FR-RUNSUMMARY-012

## Actor

Owner.

## Preconditions

- A factory run of one issue in GitHub Actions has finished or stopped.

## Main flow

1. The run executes `tests` (4 minutes, its gate passes) and `implement` (12 minutes, its gate fails on the last attempt) and stops.
2. At the end of the run the factory writes the run's summary page.
3. The owner opens the run in GitHub Actions and reads, under `Stages of #<issue>`, a table with the columns `Stage`, `Attempt`, `Round`, `Result`, `Duration`, `Log`.
4. The table has two rows, in the order the stages ran: `tests · 1 · 1 · ✅ · 4m` and `implement · 1 · 1 · ❌ gate failed · 12m`.
5. The owner follows the `Log` link of the `implement` row to its stage group in the `Factory` step's log.
6. The owner finds the same durations in the progress comment of the issue (UC-RUNSUMMARY-003).

## Alternative and error flows

- **4a. A stage fails its gate and a later attempt passes:** both attempts have a row (`tests · 1 · 1 · ❌ gate failed · 3m`, `tests · 2 · 1 · ✅ · 5m`).
- **4b. The run stops at a stage for another reason** (blocked report, usage limit, error, questions): that row's `Result` is the state and failure reason of the progress comment's stop table: `❌ blocked`, `❌ usage limit`, `❌ error`, or `⏸` for a stop waiting for the owner (`spec · 1 · 1 · ⏸ · 2m`).
- **4c. The run was relaunched** (for example at `implement` after a usage limit): the table starts at `implement`; stages that passed in an earlier run, stages skipped and stages not reached have no row.
- **4d. A stage without an agent** (`pr`, `merge`): its duration runs from the start of the stage's work to its end.
- **4e. A duration under one minute or over one hour:** `45s`; `1h 05m`.

## Postconditions

- The summary page holds exactly one row per stage attempt the run executed, each with its result, duration and log link. The run's outcome is unchanged.

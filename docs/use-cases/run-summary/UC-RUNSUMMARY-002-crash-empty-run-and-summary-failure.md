# UC-RUNSUMMARY-002: A crashed run, an empty run, a local run and a summary that cannot be written

**Covers:** FR-RUNSUMMARY-006, FR-RUNSUMMARY-007, FR-RUNSUMMARY-008, FR-RUNSUMMARY-009, FR-RUNSUMMARY-011

## Actor

Owner.

## Preconditions

- A factory run of one issue, in GitHub Actions or locally.

## Main flow

1. The run crashes in `implement` after 7 minutes, after earlier stages ran.
2. The factory still writes the run's summary page.
3. The owner opens the run and reads the table under `Stages of #<issue>`: the attempts before `implement`, then `implement · 1 · 1 · ❌ error · 7m`.

## Alternative and error flows

- **1a. The run stops before any stage attempt starts:** the summary page shows the heading `Stages of #<issue>` and the line `No stage ran in this run.` instead of a table.
- **1b. A local run:** no run summary table is written (there is no summary page); the progress comment shows durations as in UC-RUNSUMMARY-003.
- **2a. The factory cannot write the summary page:** it logs one line saying so; the run's outcome (success, stop, failure) is unchanged.
- **3a. A stage attempt's start time is unknown** (it started before this change was installed): its row shows `—` as its duration, and the progress comment shows that stage line with no duration.

## Postconditions

- The table lists every attempt the crashed run reached, or the no-stage line. Writing the summary never stopped or failed the run.

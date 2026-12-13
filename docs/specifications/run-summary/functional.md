# The stages of a run in the Actions job summary, and their durations

## Purpose

The owner who opens a factory run in GitHub Actions sees only its log: which stages the run executed, how each ended and how long each took is nowhere at a glance, and no duration is shown anywhere. The factory must write, on the run's summary page, a table of every stage attempt the run executed with its result, its duration and a link to its stage group in the log; and the progress comment (`docs/specifications/progress-comment/functional.md`) must show each finished stage's duration. Use case 3 of #85; it builds on the stage groups of #86 (`docs/specifications/run-log-groups/functional.md`) and the progress comment of #87.

## Actors

- **Owner**: opens a factory run in GitHub Actions and reads its summary page; follows a change from its issue.
- **Factory**: runs the stages of one issue (`factory run`), writes the run summary table and keeps the progress comment.

## Definitions

- **Summary page**: the page GitHub Actions shows for a workflow run, where a job's summary appears.
- **Run summary table**: the table the factory writes on the summary page of a factory run, one row per stage attempt that run executed.
- **Stage duration**: the wall-clock time from the start of one attempt of a stage to the end of that attempt's gate: from the start of the stage's agent (the first agent, for `review` with its two reviewers) to the end of its gate. The project's hooks for the stage (`hook_before_<stage>`, `hook_after_<stage>`) are never part of it, on any attempt (#140). For a stage without an agent (`pr`, `merge`), from the start of the stage's work to its end. An attempt that the run stops before its gate ends (a blocked report, questions, a crash, a usage limit) ends when the run stops it.
- **Duration format**: under one minute, `<s>s` (`45s`); under one hour, whole minutes rounded down, `<m>m` (`4m`, `12m`); from one hour, `<h>h <m>m` (`1h 05m`, minutes on two digits).

## Scope

- Every `factory run` of one issue in GitHub Actions, from whichever stage it starts or resumes, including runs relaunched by the supervisor: the run summary table.
- The progress comment of every `factory run`, in GitHub Actions and locally: the stage durations.

## Exclusions

- Cost per stage.
- A run summary table for a local run (it has no summary page), and for `repair`, `tickets`, supervisor and update runs.
- Any change to the stop comment, the issue body or the labels.
- Any change to the log and its stage groups.

## Behaviour

### The run summary table

- At the end of a factory run in GitHub Actions, whether the run ends, stops, or crashes, the summary page of the run shows, under a heading `Stages of #<issue>`, a table with the columns, in this order: `Stage`, `Attempt`, `Round`, `Result`, `Duration`, `Log`.
- The table has one row per stage attempt this run executed, in the order they ran: the same attempts as the run's stage groups (FR-LOGGROUP-001), with the same stage name, attempt and round as the group name (FR-LOGGROUP-002).
- Only stages this run executed are listed: stages that passed in an earlier run, stages skipped and stages not reached have no row. (The progress comment keeps the whole change.)
- `Result` is one of:

  | The attempt | Result |
  |---|---|
  | passed its gate (or, for a stage without a gate, ended normally) | `✅` |
  | failed its gate, whether or not a later attempt follows | `❌ gate failed` |
  | was the stage at which the run stopped | the state and failure reason of the progress comment's stop table (FR-PROGRESS-009): `❌ gate failed`, `❌ blocked`, `❌ usage limit`, `❌ error`, or `⏸` for a stop waiting for the owner |

- `Duration` is the attempt's stage duration, in the duration format.
- The time the stage's before hook takes is not in any duration: a first attempt, which runs the before hook, is measured like its retries, which do not. The before hook's output still falls inside the attempt's log group (FR-LOGGROUP-007).
- `Log` links to that attempt's stage group in the `Factory` step's log of this run.
- A run that executed no stage attempt (it stopped before any started) shows the heading and the line `No stage ran in this run.` instead of the table.

### Crashes

- A run that crashes or is stopped by an error still writes the table for the stage attempts it reached: the attempt in progress when it crashed has the result `❌ error` and its duration up to the crash.

### Durations in the progress comment

- Each finished stage line of the progress comment (passed, failed, stopped waiting for the owner) shows its duration in parentheses right after the stage name: `✅ tests (4m)`, `❌ implement (12m) gate failed`, `⏸ spec (3m)`.
- A stage line's duration is the sum of the stage durations of all its attempts in its section, across runs (a stage stopped in one run and resumed in the next adds both runs' attempts).
- Running, pending and skipped stage lines show no duration. A stage line that runs again (resumed in a later run) shows no duration while running, and its new total once finished.
- Durations are shown the same way in GitHub Actions and in local runs.

## Failure flows

- When the factory cannot write the summary page, it logs one line saying so and the run's outcome is unchanged; writing the summary never stops or fails the run.
- When a stage's start time is unknown (an attempt started before this change was installed), the row shows `—` as its duration, and the progress comment shows that stage line with no duration.

## Requirements

- **FR-RUNSUMMARY-001**: At the end of every factory run in GitHub Actions (ended, stopped or crashed), the run's summary page holds, under the heading `Stages of #<issue>`, a table with the columns `Stage`, `Attempt`, `Round`, `Result`, `Duration`, `Log`, in this order.
- **FR-RUNSUMMARY-002**: The table has exactly one row per stage attempt the run executed, in the order they ran, with the stage, attempt and round of its stage group; stages that the run did not execute have no row.
- **FR-RUNSUMMARY-003**: Each row's `Result` is `✅`, `❌ gate failed`, or, for the attempt at which the run stopped, the state and failure reason of FR-PROGRESS-009, as defined above.
- **FR-RUNSUMMARY-004**: Each row's `Duration` is the attempt's wall-clock time from the start of its stage's agent to the end of its gate (for `pr` and `merge`, the stage's work), in the duration format.
- **FR-RUNSUMMARY-005**: Each row's `Log` links to that attempt's stage group in the `Factory` step's log of the run.
- **FR-RUNSUMMARY-006**: A run that crashes writes the table for the attempts it reached; the attempt in progress shows `❌ error` and its duration up to the crash.
- **FR-RUNSUMMARY-007**: A run that executed no stage attempt shows the heading and `No stage ran in this run.`.
- **FR-RUNSUMMARY-008**: A local run writes no run summary table.
- **FR-RUNSUMMARY-009**: A failure to write the summary page is logged on one line and never changes the run's outcome.
- **FR-RUNSUMMARY-010**: In the progress comment, each passed, failed or stopped stage line shows, in parentheses right after the stage name, the sum of the durations of its attempts in its section, in the duration format; running, pending and skipped lines show none.
- **FR-RUNSUMMARY-011**: A duration that cannot be known shows `—` in the table and no duration in the progress comment.
- **FR-RUNSUMMARY-012**: The workflow reference (`core/docs/WORKFLOW.md`) and `docs/OPERATING.md` describe the run summary table and the stage durations; `CHANGELOG.md` has an entry for the change.
- **FR-RUNSUMMARY-013**: The time taken by a stage's before hook (`hook_before_<stage>`) is excluded from the stage duration of its first attempt, in the table row and in the progress comment's duration, and the hook's output stays inside that attempt's log group. The workflow reference's duration definition says that the hooks before and after a stage are excluded, and `CHANGELOG.md` has an entry for the fix.

## Acceptance criteria

- A run doing `tests` (4 min, passes) and `implement` (12 min, its gate fails and the run stops; `FACTORY_MAX_ATTEMPTS=1`) → the summary page shows two rows: `tests · 1 · 1 · ✅ · 4m` and `implement · 1 · 1 · ❌ gate failed · 12m`, each with a link to its stage group; the progress comment shows `✅ tests (4m)` and `❌ implement (12m) gate failed`.
- `tests` fails its gate once (3 min) then passes (5 min) → two rows `tests · 1 · 1 · ❌ gate failed · 3m` and `tests · 2 · 1 · ✅ · 5m`; the progress comment shows `✅ tests (8m)`.
- A run relaunched at `implement` after a usage limit → its table starts at `implement`; the stages that passed in the first run have no row, and keep their durations in the progress comment.
- A run that crashes in `implement` after 7 minutes → the table lists the attempts before it and `implement · 1 · 1 · ❌ error · 7m`.
- A run stopped by questions at `spec` after 2 minutes → one row `spec · 1 · 1 · ⏸ · 2m`; the progress comment shows `⏸ spec (2m)`.
- A stage of 45 seconds shows `45s`; one of 65 minutes shows `1h 05m`.
- A local run → no summary table; the progress comment shows the durations the same way.
- A project whose `hook_before_tests` takes 3 minutes, then a `tests` attempt of 4 minutes from its agent's start to the end of its gate, which passes → the row is `tests · 1 · 1 · ✅ · 4m` and the progress comment shows `✅ tests (4m)`, not `7m`; the hook's output is in the `tests` attempt 1 log group.

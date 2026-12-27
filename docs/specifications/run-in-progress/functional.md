# An issue with a run in progress is busy; a run cancelled before any step never ran

## Purpose

The owner must be able to trust the supervisor's count of issues in development. Two owner comments in a row start two runs of the same issue; the newer one waits in the issue's concurrency group and is cancelled there, with a job that ran no step, while the older one keeps working. Today the supervisor reads that cancelled run as the issue's last run: it shows `cancelled by hand, waiting for the owner`, counts the issue as free and launches another issue, so more than `FACTORY_MAX_ACTIVE` issues run at once (seen with #212: `3 of 2`, four runs working). Use case of #231 (issue #232).

## Actors

- **Owner**: posts comments on issues in the factory, cancels runs by hand at times, reads the supervisor's summary or runs `factory supervise --dry-run`.
- **Supervisor**: on each pass, decides for every issue in the factory whether to relaunch, repair, give up or wait, counts the issues in development and launches from the queue while fewer than `FACTORY_MAX_ACTIVE` are.

## Definitions

- **Run that never ran**: a factory run that ended `cancelled` before any job of it ran a step: cancelled while queued (no job) or while waiting in the issue's concurrency group (a job with no steps).
- **Run that counts as run**: a completed factory run that is not a run that never ran.

## Scope

- Which runs of an issue the supervisor reads to decide its action and summary line, and whether the issue counts in development, including `factory supervise --dry-run`.
- The *Supervisor* section of `core/docs/WORKFLOW.md` and a changelog fragment.

## Exclusions

- Stopping two close owner comments from starting two runs (the workflow's concurrency group already keeps one at a time).
- Changing `FACTORY_MAX_ACTIVE` or the queue order.
- The time-limit rules (run-time-limit specification) and the relaunch of an owner comment that started no run: unchanged.

## Behaviour

### Success flows

- An issue has a run queued or in progress, whatever runs of it were created later and cancelled: the summary line reads `a run is queued or in progress`, the issue takes one place in development, and the supervisor relaunches, repairs and gives up nothing for it.
- An issue's newest completed runs never ran: the supervisor skips them and reads the latest run that counts as run, as it already does for a run cancelled with no job.
- A run cancelled after its job ran at least one step, short of the time limit: `cancelled by hand, waiting for the owner`, as today.
- A run cut by its time limit: retried like a crash, as today.
- An owner comment whose only run never ran (including one with a job and no steps): relaunched once, as for a run cancelled while queued today.
- While an issue's run is working, the queue never launches another issue in its place.

### Failure flows

- When the steps of a cancelled run's job cannot be read, the run keeps today's handling: it counts as run.

### Empty states

- An issue none of whose runs counts as run is handled as an issue with no run, as today for runs cancelled while queued.

## Requirements

- **FR-RUNBUSY-001**: An issue with at least one factory run not completed (queued, waiting or in progress) is busy, whatever its runs created after that run: its summary line reads `a run is queued or in progress`, it counts in development, and the supervisor takes no relaunch, repair or give-up action for it.
- **FR-RUNBUSY-002**: A completed factory run that ended `cancelled` counts as run only when a job of it ran at least one step; a cancelled run whose job ran no step is skipped exactly like a run cancelled with no job.
- **FR-RUNBUSY-003**: Among an issue's completed runs, the run the supervisor reads for its decision and summary line is the latest that counts as run.
- **FR-RUNBUSY-004**: A run cancelled after its job ran at least one step, for less than the job time limit, with no stop marker after it, still reads `cancelled by hand, waiting for the owner` (FR-TIMELIMIT-003); a run cut by its time limit is still retried like a crash (FR-TIMELIMIT-001).
- **FR-RUNBUSY-005**: An owner comment whose runs all never ran (FR-RUNBUSY-002) is relaunched once after the usual wait, as an owner comment that started no run is today.
- **FR-RUNBUSY-006**: With `FACTORY_MAX_ACTIVE` issues busy under FR-RUNBUSY-001, the supervisor launches no issue from the queue, and its queue line reports exactly that number of issues in development.
- **FR-RUNBUSY-007**: A cancelled run whose job steps cannot be read counts as run.
- **FR-RUNBUSY-008**: `factory supervise --dry-run` prints the same decisions, summary lines and queue line as a real pass for these runs, and launches, labels and comments nothing.
- **FR-RUNBUSY-009**: `core/docs/WORKFLOW.md`, section *Supervisor*, says that a run cancelled before its job ran any step (waiting in the concurrency group) counts as never run, and that an issue with a run in progress is in development whatever newer runs were cancelled; a `changelog.d/` fragment says: "The supervisor no longer takes an issue whose run is working for one cancelled by hand when a newer run of it was cancelled while waiting, so it never launches more issues than FACTORY_MAX_ACTIVE."

## Acceptance criteria

- Runs: A in progress (created 18:40:18), B cancelled with a job of 0 steps (created 18:41:00) → `a run is queued or in progress`, busy.
- Runs: A completed `success`, B cancelled with a job of 0 steps, no stop marker → `last run success, no stop` (A is read).
- Runs: A cancelled after 5 of 7 steps, its job ran 12 minutes, time limit 240 → `cancelled by hand, waiting for the owner`, not busy.
- Runs: A cancelled after its job ran 240 minutes, time limit 240 → retried like a crash.
- Owner comment, its only run cancelled with a job of 0 steps, wait elapsed → relaunched once (`the owner comment started no run`).
- Two issues with a run in progress, `FACTORY_MAX_ACTIVE=2`, one of them with a newer run cancelled with 0 steps → `queue: 2 of 2 in development`, nothing launched.

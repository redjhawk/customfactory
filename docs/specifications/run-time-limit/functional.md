# A factory run cut by its time limit is retried like a crash

## Purpose

The factory workflow's job has a time limit (`timeout-minutes`, 240 in this project). GitHub ends a job that reaches it with the run conclusion `cancelled`, the same as a run the owner cancels by hand, never `timed_out`. Today the supervisor answers `last run cancelled, no stop` for both and does nothing, so the issue keeps its stage label, its request keeps the focus and the whole queue stands still (seen with #129: 38 hours). The owner's queue must keep moving: a run cut by its time limit gets exactly the crash treatment. Use case of #206 (issue #207).

## Actors

- **Owner**: cancels a run by hand at times; reads the supervisor's summary or runs `factory supervise --dry-run`.
- **Supervisor**: on each pass, decides for every issue in the factory whether to relaunch, repair, give up or wait, and writes its summary.

## Definitions

- **Job time limit**: the time limit of the factory workflow's job (`timeout-minutes`).
- **Run cut by its time limit**: a factory run that ended `cancelled` and whose job ran for at least the job time limit.
- **Run cancelled by hand**: a factory run that ended `cancelled` and whose job ran, but for less than the job time limit.
- **Crash**: a factory run that ended without a stop marker after it in a way the supervisor retries (today `failure` or `timed_out`): relaunch after 15, 30 and 45 minutes, at most 3 counted relaunches per stage and round, then a repair.

## Scope

- The supervisor's decision and summary line for an issue whose last run that ran its job ended `cancelled`, including `factory supervise --dry-run`.
- The supervisor section of `core/docs/WORKFLOW.md` and a changelog fragment.

## Exclusions

- Changing the job time limit.
- Making runs resume faster or splitting long stages so a run fits the limit.
- Commenting on the issue when a run is cancelled by hand.
- Freeing the request focus when a run is cancelled by hand: the request keeps the focus, as today.
- Runs cancelled while queued (their job never ran): handled as today.

## Behaviour

### Success flows

- A run cut by its time limit, with no stop marker reported after it: the supervisor treats it as a crash. The waits count from the run's end; it relaunches the issue after 15, 30 and 45 minutes (one counted relaunch each, with its usual relaunch comment) and, once those retries are spent on the same stage and round, starts a repair, exactly as for a run that ended `failure`. Before a retry time, the summary shows the issue waiting for that retry, like any crash.
- A run cancelled by hand, with no stop marker after it: the supervisor launches, relaunches and repairs nothing for the issue, does not count it as busy, and its summary line for the issue reads `cancelled by hand, waiting for the owner`.
- A stop marker reported after a cancelled run (either kind): the stop marker decides, as today.
- An owner comment after a cancelled run: handled as today.

### Failure flows

- When the job's duration or the job time limit of a cancelled run cannot be known, the run is not counted as cut by its time limit: it is handled as a run cancelled by hand (no relaunch, reason `cancelled by hand, waiting for the owner`).

## Requirements

- **FR-TIMELIMIT-001**: A factory run that ended `cancelled` whose job ran for at least the job time limit, with no stop marker after it, is handled exactly like a run that ended `failure`: relaunches after 15, 30 and 45 minutes counted from the run's end, at most 3 counted relaunches per stage and round, then a repair.
- **FR-TIMELIMIT-002**: Before its retry time, such a run leaves the issue busy and the summary shows it waiting for that retry (as for any crash), never `last run cancelled, no stop`.
- **FR-TIMELIMIT-003**: A factory run that ended `cancelled` whose job ran for less than the job time limit, with no stop marker after it, is never relaunched or repaired by the supervisor, does not count as busy, and its summary line reads `cancelled by hand, waiting for the owner`.
- **FR-TIMELIMIT-004**: No supervisor summary line reads `last run cancelled, no stop` any more.
- **FR-TIMELIMIT-005**: A stop marker reported after a cancelled run decides the supervisor's action, whatever the run's duration, as today.
- **FR-TIMELIMIT-006**: A run cancelled while queued (its job never ran, or ran no step: FR-RUNBUSY-002) is skipped, never read as cancelled by hand.
- **FR-TIMELIMIT-007**: A cancelled run whose job duration or job time limit cannot be determined is handled as a run cancelled by hand (FR-TIMELIMIT-003).
- **FR-TIMELIMIT-008**: `factory supervise --dry-run` prints the same decision and summary as a real pass for these runs, and launches, labels and comments nothing.
- **FR-TIMELIMIT-009**: `core/docs/WORKFLOW.md`, section *Supervisor and repair*, says that a run ended by the job time limit (which GitHub reports as cancelled) is resumed like a crash, and that a run cancelled by hand is never relaunched and shows `cancelled by hand, waiting for the owner` in the summary; a `changelog.d/` fragment says: "The supervisor retries a factory run cut by its job's time limit like a crash, instead of leaving the queue stuck; a run cancelled by hand says so in the summary."

## Acceptance criteria

- Last run cancelled, its job ran 240 minutes, limit 240, no stop marker, ended 20 minutes ago, no earlier relaunch → relaunch (crash, first retry).
- Same run, ended 5 minutes ago → no action; the summary shows the issue waiting for retry 1 of 3.
- Same situation after three counted relaunches on the same stage and round → repair.
- Last run cancelled after 37 minutes, limit 240 → no relaunch; summary `cancelled by hand, waiting for the owner`; the issue is not busy.
- Last run cancelled at 240 minutes, but a `blocked` stop marker came after it → handled by the stop marker, as today.
- `factory supervise --dry-run` on the #129 situation (cancelled at 240 minutes, stage label, no stop) prints a relaunch, not `last run cancelled, no stop`, and changes nothing on GitHub.

# UC-TIMELIMIT-001 A run cut by its time limit is retried like a crash

**Covers:** FR-TIMELIMIT-001, FR-TIMELIMIT-002, FR-TIMELIMIT-004, FR-TIMELIMIT-005

## Actor

Supervisor; owner (reads the summary).

## Preconditions

- An issue is in the factory (it has a stage label).
- Its last factory run ended `cancelled`, and its job ran for at least the job time limit (for example 240 minutes with a limit of 240).
- No stop marker was reported after that run.

## Main flow

1. On its next pass, the supervisor finds the run cut by its time limit and treats it as a crash.
2. Before the first retry time (15 minutes after the run's end), the issue stays busy and the summary shows it waiting for retry 1 of 3. Nothing is launched.
3. Once 15 minutes have passed, the supervisor relaunches the issue with its usual relaunch comment (one counted relaunch).
4. If the run is cut again, the supervisor relaunches after 30 and then 45 minutes.
5. Once 3 counted relaunches are spent on the same stage and round, the supervisor starts a repair, as for a run that ended `failure`.

## Alternative and error flows

- **A1, a stop marker came after the cancelled run:** the stop marker decides, whatever the run's duration (for example a `blocked` marker is handled as a blocked stop). Steps 2 to 5 do not apply.
- **A2, the owner commented after the run:** handled as today.
- **A3, the retried run ends differently:** it follows the usual rules for its conclusion.

## Postconditions

- The issue keeps moving: it is relaunched or repaired instead of holding the request focus forever.
- No summary line reads `last run cancelled, no stop`.

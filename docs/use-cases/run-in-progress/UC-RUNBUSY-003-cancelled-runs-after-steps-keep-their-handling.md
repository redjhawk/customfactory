# UC-RUNBUSY-003 A run cancelled after its steps keeps its handling

**Covers:** FR-RUNBUSY-004, FR-RUNBUSY-008

## Actor

Owner; supervisor.

## Preconditions

- An issue is in the factory, with no run in progress and no stop marker after its last run.
- The last run ended `cancelled` and its job ran at least one step.

## Main flow

1. The owner cancels the run by hand after 5 of 7 steps, 12 minutes into a job whose time limit is 240.
2. The supervisor counts the run as run, since its job ran steps, and sees it ended short of the time limit.
3. The summary line reads `cancelled by hand, waiting for the owner`; the issue is not busy and nothing is relaunched.
4. The owner runs `factory supervise --dry-run`. It prints the same decision and summary line as a real pass, and launches, labels and comments nothing.

## Alternative and error flows

- **A1, the job ran 240 minutes against a limit of 240:** the run was cut by its time limit and is retried like a crash.
- **A2, a newer run was also cancelled with 0 steps:** it is skipped; the older cancelled run is read and decides as above.

## Postconditions

- Time-limit and cancelled-by-hand handling are unchanged.
- A dry run changes nothing.

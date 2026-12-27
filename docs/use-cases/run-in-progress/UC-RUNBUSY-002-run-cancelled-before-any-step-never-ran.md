# UC-RUNBUSY-002 A run cancelled before any step counts as never run

**Covers:** FR-RUNBUSY-002, FR-RUNBUSY-003, FR-RUNBUSY-005, FR-RUNBUSY-007

## Actor

Supervisor; owner.

## Preconditions

- An issue is in the factory, with no run in progress.
- Its newest completed run was cancelled while waiting in the concurrency group: its job exists and ran 0 steps.

## Main flow

1. The supervisor starts a pass and lists the completed runs of the issue.
2. It skips the newest run, as it skips a run cancelled with no job, because its job ran no step.
3. It reads the latest earlier run that counts as run: A, completed `success`, with no stop marker after it.
4. The summary line for the issue reads `last run success, no stop`.

## Alternative and error flows

- **A1, the owner comment's only run never ran:** no run counts as run; the issue is handled as one with no run. After the usual wait, the supervisor relaunches it once (`the owner comment started no run`).
- **A2, the steps of the cancelled run's job cannot be read:** the run counts as run and keeps today's handling.
- **A3, the earlier run is itself cancelled before any step:** it is skipped too, and the supervisor reads the one before it.

## Postconditions

- A run that never ran is never shown as `cancelled by hand, waiting for the owner`.
- The issue is relaunched at most once for the owner comment.

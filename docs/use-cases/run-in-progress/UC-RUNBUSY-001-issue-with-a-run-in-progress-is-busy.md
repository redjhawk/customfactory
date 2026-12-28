# UC-RUNBUSY-001 An issue with a run in progress is busy, whatever newer runs were cancelled

**Covers:** FR-RUNBUSY-001, FR-RUNBUSY-006

## Actor

Owner; supervisor.

## Preconditions

- An issue is in the factory (it has a stage label).
- `FACTORY_MAX_ACTIVE` is 2. Two issues have a run working; the queue holds more issues.
- The owner posted two comments a few seconds apart on one of the two issues: run A is in progress (created 18:40:18), run B was cancelled while waiting in the concurrency group, with a job of 0 steps (created 18:41:00).

## Main flow

1. The supervisor starts a pass.
2. It finds that the issue has a run not completed (A), and reads that before any newer cancelled run.
3. The summary line for the issue reads `a run is queued or in progress`; the supervisor relaunches, repairs and gives up nothing for it.
4. The issue counts as one place in development, with the other working issue.
5. The queue line reads `queue: 2 of 2 in development`, and no issue is launched from the queue.

## Alternative and error flows

- **A1, run A is queued or waiting, not yet in progress:** the same outcome.
- **A2, several newer runs were cancelled with no steps:** the same outcome; the issue still takes one place.

## Postconditions

- The factory never works on more issues than `FACTORY_MAX_ACTIVE`.
- No summary line reads `cancelled by hand, waiting for the owner` for this issue.

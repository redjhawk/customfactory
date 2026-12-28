# UC-ENVBASE-003: An environment stop that passes on the base branch goes to repair

**Covers:** FR-ENVBASE-005, FR-ENVBASE-006, FR-ENVBASE-007

## Actor

Factory run and supervisor.

## Preconditions

- A stage ended with `Category: environment`, not about a download.

## Main flow

1. The factory runs the base check on a separate worktree of the latest base branch, with the suite of the issue's component (for a server issue, the server suite).
2. The suite passes: the cause is not the base branch.
3. The run stops `blocked-env` with `factory:blocked`, as before this change.
4. The supervisor repairs the stop.

## Alternative and error flows

- **1a. The base check cannot run** (the worktree of the base branch cannot be prepared, or its setup fails): the run's log says the base check could not run; the run stops `blocked-env` with `factory:blocked` and the supervisor repairs it, as in steps 3 and 4.

## Postconditions

- The issue is stopped `blocked-env` and no base bug is opened.

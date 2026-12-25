# UC-ENVBASE-001: An environment stop that also fails on the base branch opens a base bug

**Covers:** FR-ENVBASE-001, FR-ENVBASE-002, FR-ENVBASE-003, FR-ENVBASE-007

## Actor

Factory run; the owner reads the stop comment and the base bug.

## Preconditions

- A stage agent (for example the developer) ended with a `blocked.md` whose first line is `Category: environment`, and the report is not about a download.
- The suite fails on the latest base branch.
- No `base-bug` issue is open.

## Main flow

1. The factory reads the category of `blocked.md` and runs the base check: it logs that it is checking the base branch for an environment report.
2. It prepares a separate worktree of the latest base branch and runs the suite there: in a monorepo, the suites of the components the change is bound to (for example `busybox sh agent/tests/run.sh` for an agent issue); without a bound component or without components, the whole suite.
3. The suite fails.
4. The factory opens a base bug as the work of a new AI request with `priority:must` (UC-AIREQ-003, UC-AIREQ-009).
5. The run stops with `factory:waiting` for that base bug. The stop comment names the base bug and quotes the failing output of the base branch.
6. No repair is started and no repair attempt is counted for the issue.

## Alternative and error flows

- **4a. A base bug is already open:** no new base bug is opened; the issue waits for the open one (UC-ENVBASE-002).
- **2a. A server issue, a passing server suite:** see UC-ENVBASE-003.

## Postconditions

- The issue is `factory:waiting` for a base bug and has no repair comment or repair attempt.
- One open base bug exists, first in the queue.

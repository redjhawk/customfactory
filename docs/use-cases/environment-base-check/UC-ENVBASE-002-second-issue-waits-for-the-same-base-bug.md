# UC-ENVBASE-002: A second issue waits for the same base bug and resumes when it is closed

**Covers:** FR-ENVBASE-004, FR-ENVBASE-010

## Actor

Factory run and supervisor; the owner fixes and closes the base bug.

## Preconditions

- A base bug is open, opened by an environment stop (UC-ENVBASE-001).
- Another issue of the same component ends a stage with `Category: environment`.

## Main flow

1. The factory runs the base check for the second issue (as in UC-ENVBASE-001, steps 1 to 3); the suite fails on the base branch.
2. Because a base bug is open, the factory opens no other one; the second issue stops `factory:waiting` for the same base bug, and its stop comment names it.
3. The base bug is fixed and closed.
4. The supervisor resumes every issue waiting for it, including those stopped by an environment report, each at its stage.

## Alternative and error flows

- **3a. The base bug is still open:** the issues keep waiting and no repair is started.

## Postconditions

- Only one base bug exists for the failing base branch.
- After its closing, all waiting issues are resumed.

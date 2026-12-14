# UC-LAUNCH-005: Issues the factory opens wait for the queue or a dispatch

**Covers:** FR-LAUNCH-008, FR-LAUNCH-009, FR-LAUNCH-010

## Actor

Factory (Supervisor and Owner act afterwards).

## Preconditions

- A run on #140 is in progress; request #89 has use cases.

## Main flow

1. The tests fail on the base branch during the run of #140.
2. The factory opens a base bug with `base-bug` and `type:technical`, as the work of its AI request, with no `ai-dev` or other label that starts or marks a run.
3. #140 waits for the base bug to be closed.
4. The supervisor's next pass launches the base bug first in the queue (or the owner dispatches it); #140 resumes when it is closed.

## Alternative and error flows

- **1a. The change of #140 is too big and the factory splits it:** each split sub-issue is opened as a sub-issue of #140 with no label that starts or marks a run. The comment on #140 says the sub-issues are launched by the supervisor's queue or by dispatch. The supervisor launches them from its queue, or the owner dispatches them.
- **1b. The owner runs `factory tickets` on request #89:** it opens the use cases and labels nothing to start a run. Its comment on the request says the use cases are launched by the supervisor's queue, or one by one by dispatch or `factory run <n>`, never by adding a label.

## Postconditions

- None of these issues started a run when opened.
- Each one is launched only by the queue or by dispatch.

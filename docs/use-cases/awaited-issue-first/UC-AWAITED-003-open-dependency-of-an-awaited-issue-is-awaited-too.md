# UC-AWAITED-003: The open dependency of an awaited issue is awaited too

**Covers:** FR-AWAITED-001, FR-AWAITED-005

## Actor

Supervisor.

## Preconditions

- One free place.
- #20 is stopped with `waiting-issue` for #10 with no owner comment after the stop.
- #10 was never launched and depends on open #9, which was never launched either.
- Nothing holds #9.

## Main flow

1. The supervisor follows the wait from #20 to #10: #10 is an awaited issue.
2. #10 depends on an open issue, so it is not launched; its line reads `blocked by #9; #20 wait for it`.
3. It follows #10 to the open issue it depends on: #9 is an awaited issue too.
4. It launches #9 before unrelated work.
5. When #9 is closed, #10 is no longer blocked and is launched as an awaited issue in a later pass; when #10 is closed, #20 resumes.

## Alternative and error flows

- **3a. #9 held:** #9 carries `factory-hold`. It is not launched and its line names the issues waiting for it; #10 stays `blocked by #9`.
- **3b. #9 already in the factory:** the walk stops at #9; it is not launched as an awaited issue.

## Postconditions

- A chain of dependencies behind a stopped issue is unlocked from its far end.

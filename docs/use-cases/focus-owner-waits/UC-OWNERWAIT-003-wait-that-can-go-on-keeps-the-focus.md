# UC-OWNERWAIT-003: A wait that can go on keeps the focus

**Covers:** FR-OWNERWAIT-003, FR-OWNERWAIT-004, FR-OWNERWAIT-009

## Actor

Supervisor.

## Preconditions

- Request #140 is in focus; request #150 has a ready use case #155.

## Main flow

1. #140 has only #228, stopped and waiting for #242, which is running (or queued, or one the factory will resume or relaunch).
2. The wait goes on without the owner, also when no place is free.
3. #140 keeps the focus and holds #150 as today. No cause line is written.

## Alternative and error flows

- **1a. #228 waits for #242 held, and #140 also has a ready #230:** #140 has a candidate and keeps the focus; #230 is launched.
- **1b. #228 waits for split #151 with open sub-issues #242 (held) and #243 (ready):** one sub-issue goes on, so the wait goes on; #140 keeps the focus.
- **1c. #228 waits for split #151 with sub-issues #242 (held) and #244 (circular):** none goes on, so the wait cannot end without the owner and the focus passes on.
- **1d. #228 waits for #242, never launched and not held, with an open dependency #260 held:** #260 decides; a dependency that can go on leaves the wait as one that goes on.
- **1e. #228 waits for #242, never launched and not held, with no open dependency:** #242 can be launched, so the wait goes on.
- **1f. The state, sub-issues or dependencies of an issue on the path cannot be read:** that path goes on, the wait goes on without the owner, no cause line is written and the pass continues.

## Postconditions

- The focus is as before this change; nothing is commented, labelled or stopped.

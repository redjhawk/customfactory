# UC-HELDLIST-001: A full factory lists every issue not launched, with its reason

**Covers:** FR-HELDLIST-001, FR-HELDLIST-003, FR-HELDLIST-004, FR-HELDLIST-006, FR-HELDLIST-007, FR-HELDLIST-008, FR-HELDLIST-009, FR-HELDLIST-012

## Actor

Owner.

## Preconditions

- `FACTORY_MAX_ACTIVE=1`, one issue is running, so no place is free; the supervisor does not wait for a usage limit.
- #30 is ready, in the request in focus. #31 belongs to a request without a priority. #32 belongs to another request with a priority.

## Main flow

1. The supervisor runs a pass.
2. The summary's queue line reads `queue: 1 of 1 in development`, with no order.
3. The summary lists three `not launched` lines, by issue number: #30 `no free place`, #31 `no priority`, #32 `request #N comes first` (N the request in focus).
4. The ranking agent is not called and no probe is run.
5. The owner reads why each issue waits. Nothing is launched, commented on or labelled.

## Alternative and error flows

- **1a. Awaited issue:** `FACTORY_MAX_ACTIVE=2`, two issues running, #242 ready and awaited by stopped #228 and #229. The queue line reads `queue: 2 of 2 in development`, and the line of #242 reads `#242	not launched	no free place; #228, #229 wait for it`.
- **1b. Awaited issue held:** #242 carries `factory-hold`. Its line reads `label factory-hold; #228, #229 wait for it`: the held reason is kept, with the waiting issues named.
- **1c. Many ready issues:** five issues are ready. Five `no free place` lines are listed and no ranking agent runs.
- **1d. Only a ready issue says `no free place`:** an issue held by `blocked by #N` keeps that reason, never `no free place`.
- **3a. Unreadable issue:** the request, the dependencies or the awaited walk of an issue cannot be read. The issue gets the line it gets in the same case when a place is free.

## Postconditions

- Every issue the queue considers that is not launched has exactly one line with one reason.
- The owner can tell from the summary why even the issue everything waits for has not been launched.

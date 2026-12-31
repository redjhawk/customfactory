# UC-WAITPLACE-001: A waiting issue leaves its place to the queue

**Covers:** FR-WAITPLACE-001, FR-WAITPLACE-002, FR-WAITPLACE-003, FR-WAITPLACE-010, FR-WAITPLACE-011

## Actor

Supervisor (the owner reads the summary).

## Preconditions

- `FACTORY_MAX_ACTIVE=1`.
- Issue #20 in the factory stopped with `waiting-issue` for open #10, with no owner comment after the stop. Nothing is running.
- Issue #30 is ready in the queue with nothing holding it.

## Main flow

1. The supervisor starts a pass and finds #20 waiting for open #10.
2. It gives #20 no place: its line shows `free` and still says `waiting for #10`.
3. The queue line reads `queue: 0 of 1 in development`.
4. A place is free, so the supervisor launches #30.

## Alternative and error flows

- **1a. Chain of waits:** `FACTORY_MAX_ACTIVE=2`, #21 waits for #20 and #20 waits for open #10. Neither takes a place.
- **1b. Base bug:** every issue in the factory waits for base bug #40, which was never launched. None takes a place, so #40 is launched like any ready candidate.
- **1c. Stop for a base bug:** an issue stopped with `base-bug` is treated the same as one stopped with `waiting-issue`.
- **1d. State unreadable:** the state of the awaited issue cannot be read. The issue is treated as waiting (no place, not resumed).
- **4a. Resumed issue waits again:** #20 was resumed after #10 closed and stops again waiting for #11. From that stop on it shows `free` and is not counted.
- **4b. Other relaunches:** relaunches after a usage limit, a retry after an error or a crash, a repair or an owner comment keep their place as before. A run started by hand ignores the places.

## Postconditions

- A waiting issue never holds a place, so it cannot stop the queue.
- The work that can go on takes the places.

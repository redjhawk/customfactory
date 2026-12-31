# UC-HELDLIST-003: With a free place the queue order stays as it is

**Covers:** FR-HELDLIST-010

## Actor

Owner.

## Preconditions

- One place is free, and the supervisor does not wait for a usage limit.
- Two issues are ready.

## Main flow

1. The supervisor runs a pass.
2. It launches one ready issue into the free place.
3. The other ready issue is listed in the queue line's order, as before.
4. Neither issue has a `not launched` line with `no free place`.

## Alternative and error flows

- **2a. Issues held for other reasons:** they keep their `not launched` lines and reasons as before.

## Postconditions

- The summary of a pass with a free place is unchanged.

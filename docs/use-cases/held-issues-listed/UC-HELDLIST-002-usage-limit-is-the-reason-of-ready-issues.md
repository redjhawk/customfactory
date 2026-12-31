# UC-HELDLIST-002: The usage limit is the reason of the ready issues

**Covers:** FR-HELDLIST-002, FR-HELDLIST-003, FR-HELDLIST-005, FR-HELDLIST-006, FR-HELDLIST-007, FR-HELDLIST-008, FR-HELDLIST-009

## Actor

Owner.

## Preconditions

- An issue waits for a usage limit reset, so the supervisor waits for the usage limit.
- #30 is ready. #31 carries `label factory-hold`.

## Main flow

1. The supervisor runs a pass.
2. The queue line reads `queue: 1 of 2 in development, waiting for the usage limit`, with no order.
3. The `not launched` lines go by issue number: #30 `waiting for the usage limit`, #31 `label factory-hold`.
4. The ranking agent is not called and no probe is run.
5. Nothing is launched, commented on or labelled.

## Alternative and error flows

- **1a. No place free as well:** every place is taken and the usage limit is awaited. The reason of #30 is `waiting for the usage limit`, not `no free place`.
- **1b. Awaited issue:** #30 is awaited by stopped #228 and #229. Its line reads `waiting for the usage limit; #228, #229 wait for it`.
- **3a. Issue held for another reason:** it shows that reason, never the usage limit.

## Postconditions

- The owner sees from the summary that the ready issues wait for the usage limit, and which issues are held for other reasons.

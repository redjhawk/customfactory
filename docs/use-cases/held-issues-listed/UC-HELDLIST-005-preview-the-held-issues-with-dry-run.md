# UC-HELDLIST-005: Preview the held issues with `--dry-run`

**Covers:** FR-HELDLIST-012, FR-HELDLIST-013

## Actor

Owner.

## Preconditions

- The setting of UC-HELDLIST-001: `FACTORY_MAX_ACTIVE=2`, two issues running, #242 ready and awaited by #228 and #229.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The queue line reads `queue: 2 of 2 in development`, with no order.
3. #242's line reads `no free place; #228, #229 wait for it`, the same lines a real pass in the same state prints.
4. Nothing is launched, labelled or commented on GitHub.

## Alternative and error flows

- **1a. Usage limit awaited:** the same lines as a real pass, with `waiting for the usage limit` as the reason of ready issues.

## Postconditions

- The owner has checked the summary without changing anything.

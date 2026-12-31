# UC-AWAITED-004: A dependency between unlaunched issues moves nothing ahead

**Covers:** FR-AWAITED-002

## Actor

Supervisor.

## Preconditions

- #31 was never launched and says it depends on #30, which is open and was never launched.
- No stopped waiting issue waits for #30, directly or through a chain, or leads to it through a split issue.

## Main flow

1. The supervisor starts a pass. No issue stopped with `waiting-issue` or `base-bug` leads to #30.
2. #30 is not an awaited issue.
3. #30 keeps its ordinary place in the queue, by request focus and priority as before.

## Alternative and error flows

- **1a. A stopped issue starts to wait:** an issue in the factory stops waiting for #31. #31 becomes awaited, and so does #30 through its dependency, from that pass on.

## Postconditions

- Only stopped issues in the factory move another issue ahead.

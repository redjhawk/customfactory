# UC-AWAITED-006: A launched awaited issue does not take the focus

**Covers:** FR-AWAITED-013

## Actor

Supervisor.

## Preconditions

- #242 of another request was launched as an awaited issue, as in UC-AWAITED-001, and is running.
- Request #140 still has #228 and #229 in the factory and holds the focus.
- #140 has a ready issue #230; the places are not all taken.

## Main flow

1. The supervisor starts a pass and chooses the request in focus.
2. #242 is an issue in the factory that stopped issues wait for, so it does not count for its own request.
3. #140 keeps the focus while it has an issue in the factory.
4. #230 is launched by the usual rules when a place is free.

## Alternative and error flows

- **3a. #140 has no issue in the factory left:** the focus goes by today's rules (FR-QUEUEPRIO-008, 009).

## Postconditions

- Launching an awaited issue does not by itself put its request ahead of the request that has the focus.

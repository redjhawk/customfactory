# UC-WAITPLACE-003: `FACTORY_MAX_ACTIVE=0` still resumes waiting issues

**Covers:** FR-WAITPLACE-009

## Actor

Supervisor (the owner lets the work in progress finish).

## Preconditions

- `FACTORY_MAX_ACTIVE=0`.
- #20 and #21 were stopped waiting for #10, which is now closed.
- New issues are ready in the queue.

## Main flow

1. The supervisor starts a pass.
2. It resumes every issue whose wait has ended, #20 and #21, with no limit on how many.
3. It launches no new issue and no update retry.

## Alternative and error flows

- **2a. Awaited issue still open:** an issue waiting for an open issue is not resumed and takes no place.

## Postconditions

- Work in progress finishes; nothing new starts.

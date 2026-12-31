# UC-AWAITED-007: The order holds without the request queue, and no place means no launch

**Covers:** FR-AWAITED-010, FR-AWAITED-011

## Actor

Owner (sets `FACTORY_QUEUE_BY_REQUEST` and `FACTORY_MAX_ACTIVE`); supervisor.

## Preconditions

- The setting of UC-AWAITED-001.

## Main flow

1. The owner sets `FACTORY_QUEUE_BY_REQUEST=off`.
2. The supervisor starts a pass and finds #242 awaited.
3. It launches #242 before #230, in the same order of the free places.

## Alternative and error flows

- **1a. `FACTORY_MAX_ACTIVE=0`:** the owner sets it instead. No new issue is launched, so #242 is not launched. Issues whose wait has ended still resume as before.

## Postconditions

- The request queue setting does not change which issues are awaited or their place in the order.
- The owner's ceiling of zero is never overridden.

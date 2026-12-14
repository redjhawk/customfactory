# UC-REQPREP-007: `factory tickets` publishes no priority on use cases

**Covers:** FR-REQPREP-010

## Actor

Owner.

## Preconditions

- A request labelled `priority:could` has a specification to split.

## Main flow

1. The owner runs `factory tickets` on the request.
2. The command creates the use case issues from the specification.
3. None of them carries a priority label.
4. The use cases take the priority of their request when the supervisor reads the queue.

## Alternative and error flows

- **2a. The request has no priority label:** the use cases are still created without one.

## Postconditions

- Only the request carries a priority label.

# UC-QUEUEPRIO-004: Set one use case aside with `factory-hold`

**Covers:** FR-QUEUEPRIO-006, FR-QUEUEPRIO-007, FR-QUEUEPRIO-010

## Actor

Owner (Supervisor acts).

## Preconditions

- Request #118 labelled `priority:should`, with ten ready use cases.
- The owner labelled the use case "FDN docs" with `factory-hold`.

## Main flow

1. The supervisor starts a pass.
2. It lists "FDN docs" once as not launched, reason `label factory-hold`.
3. It keeps the other nine use cases as candidates in sub-issue order and launches them one after another across passes.

## Alternative and error flows

- **3a. All open use cases of the request are held or closed:** the request is not in focus; its issues already in the factory go on, and other requests may take the focus.
- **2a. The owner removes `factory-hold`:** at the next pass the use case is a candidate in its sub-issue place.

## Postconditions

- The held use case was not launched.
- The rest of its request was developed in order.

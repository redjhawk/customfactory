# UC-WAITPLACE-004: Preview the waiting places with `--dry-run`

**Covers:** FR-WAITPLACE-002, FR-WAITPLACE-007, FR-WAITPLACE-012

## Actor

Owner.

## Preconditions

- An issue waits for an open issue, another issue's wait has ended, or both, in any of the situations of UC-WAITPLACE-001 to 003.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The output shows the same decisions, summary lines and queue line as a real pass: the waiting issue is `free` with `waiting for #N`, the queue line does not count it, and an issue whose wait has ended without a place is listed as waiting for a place.
3. Nothing is launched, resumed, labelled or commented on GitHub.

## Alternative and error flows

- **2a. Free place for an ended wait:** the line says the issue would be resumed, and nothing is resumed.

## Postconditions

- GitHub and the factory state are unchanged.

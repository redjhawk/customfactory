# UC-UPDRETRY-006: Preview update retries with `--dry-run`

**Covers:** FR-UPDRETRY-017

## Actor

Owner.

## Preconditions

- #213 was given up on with 1.4.0; 1.6.0 is installed; a place is free.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The output prints the line `#213 tried again after the update from 1.4.0 to 1.6.0`, and the same decisions and lines as a real pass for the other cases (waiting for a place, unknown version, unreadable installed version).
3. Nothing is launched, labelled or commented on GitHub.

## Alternative and error flows

- **2a. Nothing is eligible:** the output has no update retry line.

## Postconditions

- The owner knows what the next real pass will do; GitHub is unchanged.

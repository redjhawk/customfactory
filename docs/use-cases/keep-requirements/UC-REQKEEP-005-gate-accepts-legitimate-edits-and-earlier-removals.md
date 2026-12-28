# UC-REQKEEP-005 The gate accepts legitimate edits and requirements the owner already removed

**Covers:** FR-REQKEEP-016, FR-REQKEEP-017

## Actor

Factory (implement gate); developer.

## Preconditions

- A change is at the `implement` stage.

## Main flow

1. The developer moves a requirement line to another line or file of the change's specifications, changes its text without emptying it, or adds a new requirement line.
2. The implement gate runs its requirement check.
3. The check passes; the change goes on.

## Alternative and error flows

- **A1, a requirement line was already deleted or emptied on the branch when the stage started** (for example by an owner's commit): the gate does not fail on it.
- **A2, the developer reworded a requirement to weaken it:** the gate cannot detect it; the prompt forbids it and the review checks it.

## Postconditions

- The gate fails only for requirements the developer deleted or emptied during the stage.

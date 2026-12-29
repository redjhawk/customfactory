# UC-REQKEEP-003 A requirement that contradicts a project rule stops as `conflict`

**Covers:** FR-REQKEEP-003, FR-REQKEEP-005 to FR-REQKEEP-011

## Actor

Developer; factory; supervisor; owner.

## Preconditions

- The technical specification needs `pino` (TS-CART-006).
- `AGENTS.md` says "No dependencies".

## Main flow

1. The developer finds that TS-CART-006 contradicts the project rule, so adding a package would not be enough.
2. The developer writes `blocked.md` whose first line is `Category: conflict` (any letter case).
3. The report quotes the requirement (ID and text) and the rule (text and the file it comes from).
4. The developer leaves every specification as it was, and installs no package.
5. The factory stops the stage: the change does not advance, the run stops with reason `conflict` and the label `factory:needs-input`.
6. The stop comment says that a requirement of the change contradicts a project rule, that only the owner can change one or the other, and quotes the report in full.
7. The progress comment shows `⏸ implement`.
8. The supervisor neither repairs nor relaunches the stop; it waits for the owner.
9. The owner changes the requirement or the rule, then comments.

## Alternative and error flows

- **A1, the developer also removed the requirement line:** the gate of UC-REQKEEP-004 fails the attempt instead.

## Postconditions

- The specifications hold every requirement line of the change, with its text, as when the stage started.
- The owner knows which requirement and which rule collide.

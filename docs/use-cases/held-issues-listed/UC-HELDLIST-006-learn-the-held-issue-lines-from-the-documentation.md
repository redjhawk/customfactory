# UC-HELDLIST-006: Learn the held issue lines from the documentation

**Covers:** FR-HELDLIST-014, FR-HELDLIST-015, FR-HELDLIST-016

## Actor

Owner, maintainer or agent reading the project.

## Preconditions

- The change is on the base branch.

## Main flow

1. The owner sees `no free place` or `#228, #229 wait for it` in a summary and opens `docs/OPERATING.md`. Next to the other reasons, it says what `no free place`, `waiting for the usage limit` and `#A, #B wait for it` mean.
2. For the detail, they open `core/docs/WORKFLOW.md`, *Supervisor and repair*: the issues not launched are listed with their reasons also when no place is free or during a usage limit, with the reasons `no free place` and `waiting for the usage limit`.
3. The next release's changelog says that the summary lists the issues that were not launched, each with its reason, also when no place is free or while it waits for a usage limit, and names the stopped issues that wait for them.

## Alternative and error flows

- None.

## Postconditions

- The meaning of the lines is found in the documentation and the changelog, and they agree.

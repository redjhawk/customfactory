# UC-REQKEEP-004 The implement gate fails on a deleted or emptied requirement

**Covers:** FR-REQKEEP-012 to FR-REQKEEP-015

## Actor

Factory (implement gate); developer; owner.

## Preconditions

- A change is at the `implement` stage; its specifications hold requirement lines such as `- TS-CART-006: ...`.

## Main flow

1. The developer deletes TS-CART-006 from the technical specification (or leaves `- TS-CART-006:` with no text).
2. The implement gate runs and checks the requirement lines of the change, whether the suite passes or not.
3. The gate fails and prints `requirement TS-CART-006 was deleted from <file>` (or `... was emptied in <file>`), one line per requirement, saying that only the owner removes or changes a requirement.
4. The factory retries the stage; the next attempt receives that output.
5. The developer restores the requirement and builds it; the gate passes.

## Alternative and error flows

- **A1, several requirements:** each is named on its own line.
- **A2, the developer deletes the requirement in every attempt:** after the last attempt the run stops for the owner as a failed gate, the output naming the requirements.
- **A3, the suite also fails:** the requirement lines are still named.

## Postconditions

- No change leaves the implement stage with a requirement deleted or emptied.

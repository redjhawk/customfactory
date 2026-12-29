# UC-REQKEEP-002 A requirement that needs a package the project lacks stops as `dependency`

**Covers:** FR-REQKEEP-003, FR-REQKEEP-004

## Actor

Developer; factory; owner.

## Preconditions

- The technical specification needs a package (for example `pino`, TS-CART-006) that the project does not have.
- The project rules allow adding dependencies.

## Main flow

1. The developer finds that TS-CART-006 needs `pino` and that adding it would be enough to build the requirement.
2. The developer writes `blocked.md` whose first line is `Category: dependency`, and says what is missing.
3. The developer leaves every specification as it was.
4. The run stops for the owner as `dependency`.
5. The owner adds the package, or decides otherwise, and answers.

## Alternative and error flows

- **A1, the project rules forbid dependencies:** adding the package would not be enough; see UC-REQKEEP-003.

## Postconditions

- The requirement is reported, not left unbuilt.
- No specification was changed.

# UC-DEPQ-009: Learn the dependency question from the documentation

**Covers:** FR-DEPQ-012

## Actor

Owner.

## Preconditions

- The change is released; the documentation is up to date.

## Main flow

1. The owner opens `core/docs/WORKFLOW.md`.
2. The `techspec` row or its stop says `techspec` stops with a dependency question when its plan needs a new package.
3. The owner opens `docs/OPERATING.md`.
4. It says how to answer: add the package on the base branch and answer in a comment, or answer to decline.
5. The owner reads the release notes: the `changelog.d/` fragment says the technical specification now asks the owner before planning a package the project does not have, with the alternative and a recommendation, so no test or code is written for a package the owner has not accepted.

## Alternative and error flows

- **4a. The question is unclear:** the page says the specifier asks again.

## Postconditions

- The owner can answer a dependency question without other help.

## Documentation changed

`core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `changelog.d/` fragment.

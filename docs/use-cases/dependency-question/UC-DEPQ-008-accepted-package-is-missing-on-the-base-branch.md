# UC-DEPQ-008: The accepted package is not on the base branch

**Covers:** FR-DEPQ-004, FR-DEPQ-006

## Actor

Owner; technical specifier; tests stage.

## Preconditions

- The owner answered accepting a package but did not add it on the base branch.

## Main flow

1. `techspec` cannot see the package and plans with it from the answer.
2. The run reaches the tests stage.
3. The tests stage finds the package missing and writes `blocked.md` with `Category: dependency`, as today.
4. The owner adds the package on the base branch and resumes the run.

## Alternative and error flows

- **1a. No agent adds the package** to make the run go on.

## Postconditions

- The run stops at the tests stage, not before; no manifest was edited by an agent.

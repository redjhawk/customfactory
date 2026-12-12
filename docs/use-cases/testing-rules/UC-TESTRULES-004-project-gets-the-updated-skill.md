# UC-TESTRULES-004: A project gets the skill with both rules

**Covers:** FR-TESTRULES-008, FR-TESTRULES-009

## Actor

Owner of a project.

## Preconditions

- The change is released.

## Main flow

1. The owner installs the factory in a project, or runs `factory update` in a project that has it.
2. The project's installed copy of `factory-testing-rules` contains both rules.
3. They read the `CHANGELOG.md` entry of the change and see the two new rules.

## Alternative and error flows

- **1a. The project already has the skill:** `factory update` replaces it like any other change to a factory skill.

## Postconditions

- The project's test authors apply both rules.

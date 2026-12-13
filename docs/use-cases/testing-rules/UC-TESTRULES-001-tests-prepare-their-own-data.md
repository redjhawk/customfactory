# UC-TESTRULES-001: Tests prepare their own data

**Covers:** FR-TESTRULES-001, FR-TESTRULES-003, FR-TESTRULES-004

## Actor

Test author.

## Preconditions

- The project has the `factory-testing-rules` skill installed.
- The task needs at least two test scenarios that use fixtures or stored data.

## Main flow

1. The test author reads the skill.
2. They find the rule that each test prepares its own data and never depends on what another test left behind or on the order of tests.
3. They write the scenarios so that each one creates its own fixtures, records, files or state.
4. They run the tests together, each one alone, and in reverse order; all pass.

## Alternative and error flows

- **2a. Reading the rule:** it names no file, stage, command or tool of the factory, so it applies to the project's language and tools.
- **3a. A scenario needs data another one builds:** the author moves that preparation into the scenario that needs it, or into a setup each scenario runs for itself.
- **2b. The existing rules:** they are still in the skill with the same meaning.

## Postconditions

- No test depends on another test or on the run order.

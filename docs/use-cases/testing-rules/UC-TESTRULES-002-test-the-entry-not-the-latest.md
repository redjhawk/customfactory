# UC-TESTRULES-002: Test the entry the test is about, not the latest

**Covers:** FR-TESTRULES-002, FR-TESTRULES-003, FR-TESTRULES-004

## Actor

Test author.

## Preconditions

- The project has the `factory-testing-rules` skill installed.
- The task is to test one entry of a growing record (a changelog or a history), for example the entry of version X, and X is not the topmost entry.

## Main flow

1. The test author reads the skill.
2. They find the rule that a test about an entry of a growing record finds it by what identifies it (version, date, key or title) and never takes the latest, first or topmost entry in its place.
3. They write the test so that it reads section X by its version and checks that section.
4. A newer entry is added above X; the test still passes.

## Alternative and error flows

- **2a. Reading the rule:** it names no file, stage, command or tool of the factory; a changelog and a history are only examples.
- **3a. The entry is absent:** the test fails and says which identifier it did not find; it does not fall back to another entry.

## Postconditions

- Adding a newer entry never breaks the test.

# UC-TESTISSUE-001: A test runs on its own fake issue

**Covers:** FR-TESTISSUE-001, FR-TESTISSUE-002, FR-TESTISSUE-003, FR-TESTISSUE-004, FR-TESTISSUE-005, FR-TESTISSUE-006

## Actor

Factory contributor (a person or a factory stage agent) who writes or changes a test in `tests/`.

## Preconditions

- The test runs the factory on an issue (`factory run <n>` or a test helper that does).
- Another test of the suite may run the factory on an issue too.

## Main flow

1. The contributor asks the test helpers for a fresh issue and receives a positive whole number.
2. They use that number to prepare the issue on the fake GitHub, to run the factory on it, and in the checks of the scenario.
3. When the scenario runs the factory more than once (a run and its resumption), they use the same number each time.
4. They run the whole offline suite (`tests/run.sh`). Every test that asks for a fresh issue gets a number no other request in that run returned, whatever the test file or the order of the tests.
5. The suite passes.

## Alternative and error flows

- **2a. The scenario needs an issue the factory does not know:** the contributor asks for a fresh issue and does not prepare it.
- **4a. A single test file run on its own** (`bash tests/<name>.test.sh`): its fresh issues are unique within that run.
- **4b. Two scenarios that used the same hand-picked number before (60, 27, 24):** each now has its own fresh issue and both pass, in any order.
- **5a. An existing test:** it keeps what it checks; only the origin of its issue number changed.

## Postconditions

- No two tests share a fake issue, so no test fails because another one ran before it.
- No test file gives a literal number as the issue of a factory run.

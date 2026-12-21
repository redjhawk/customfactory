# UC-TESTISSUE-002: A hand-picked issue number fails the offline tests

**Covers:** FR-TESTISSUE-007, FR-TESTISSUE-008, FR-TESTISSUE-009

## Actor

Factory contributor who writes or changes a test in `tests/`.

## Preconditions

- The contributor adds or changes a test that runs the factory on an issue.

## Main flow

1. The contributor writes `factory run 70`, or calls a test helper that runs the factory with a literal issue number.
2. They run the offline tests.
3. The check for hand-picked issue numbers fails. It names each offending file and line and says to ask the test helpers for a fresh issue instead, naming how.
4. The contributor replaces the literal number with a fresh issue.
5. They run the offline tests again; the check passes and prints nothing beyond its own pass line.

## Alternative and error flows

- **1a. The literal number is only in a test's name or message** (for example `factory run 42` in a check title): it is refused too, since the number no longer matches the run.
- **1b. The number is not the issue of a factory run** (a dependency `#N`, an issue in a supervisor queue fixture, a pull request, a workflow run or job id, a comment id, a duration): it is not refused.
- **1c. The test passes a non-numeric issue on purpose** (`factory run abc`) to show that the issue must be a number: it is not refused.
- **3a. Several offending lines:** each is listed with its file and line.

## Postconditions

- No test file in `tests/` picks a fake issue number by hand.

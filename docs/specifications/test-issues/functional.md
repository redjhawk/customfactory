# Test issues: every factory test runs on its own fake issue

## Purpose

The factory's offline tests run the factory on fake issues whose numbers each test picks by hand. Two tests that pick the same number can share what one run left behind (its comments, labels, branch, state), so one test breaks the other depending on which runs first (#79's TC-012 and #87's TC-034 both ran issue 60). The test helpers must hand out a fresh fake issue on request, every existing test must use it, and the offline tests must refuse a hand-picked one. Use case of request #127.

## Actors

- **Factory contributor**: a person or factory stage agent who writes or changes a test in `tests/`.
- **Offline suite**: `tests/run.sh`, and any single test file run on its own.

## Definitions

- **Fake issue**: the issue a test runs the factory on (`factory run <n>`, or a test helper that runs the factory on an issue), together with what the test prepares for it on its fake GitHub.
- **Fresh issue**: a fake issue number the test helpers hand out on request.

## Scope

- The helpers shared by the offline tests in `tests/`, and every test file in `tests/` that runs the factory on an issue.
- A new check in the offline tests that refuses hand-picked fake issue numbers.
- The README section on the factory's tests, and `CHANGELOG.md`.

## Exclusions

- Changelog checks: the sibling use case of #127.
- `evals/`: behavioural evaluations are not offline tests.
- Numbers that are not the issue a test runs the factory on: other issues a test describes as data (a dependency `#N`, issues in a supervisor queue fixture, a pull request, a workflow run or job id, a comment id, a duration), and non-numeric inputs a test passes on purpose to show that the issue must be a number.
- The factory's own behaviour: no change to `factory run` or any other command.

## Behaviour

### Fresh issues

- A test asks the test helpers for a fresh issue and receives a positive whole number it then uses everywhere it needs that issue: to prepare it on its fake GitHub, to run the factory on it (once or several times, for example a run and its resumption), and in its checks.
- No two requests for a fresh issue in one run of the offline suite return the same number, across all test files of that run.
- A single test file run on its own (`bash tests/<name>.test.sh`) also gets fresh issues, unique within that run.
- A scenario that needs an issue the factory does not know (an unknown issue) uses a fresh issue it does not prepare.

### Existing tests

- Every test in `tests/` that runs the factory on an issue takes that issue from the helpers instead of a number written in the test. Each test keeps what it checks; only where its issue number comes from changes.
- After the change, the whole offline suite passes, and two scenarios that used the same number before (60, 27, 24) each run on their own issue and pass whatever order they run in.

### Refusing hand-picked numbers

- The offline tests fail when a test file in `tests/` gives a number written in the code as the issue of a factory run: `factory run` followed by a literal number, or a call to a test helper that runs the factory with a literal number as its issue.
- The failure names each offending file and line, and says to ask the test helpers for a fresh issue instead (naming how).
- The same text in a test's name or message (for example `factory run 42` in a check title) is refused too, since that number no longer matches the run.
- When no test file picks a number by hand, this check passes and prints nothing beyond its own pass line.

## Failure flows

- A contributor adds `factory run 70` to a test → the offline tests fail, naming the file and line and telling them to ask for a fresh issue.
- A contributor adds a call to a helper that runs the factory with a literal issue → same failure.

## Requirements

- **FR-TESTISSUE-001**: The test helpers in `tests/` hand out a fresh fake issue, a positive whole number, on request.
- **FR-TESTISSUE-002**: No two fresh issues handed out in one run of `tests/run.sh` are the same, across all its test files.
- **FR-TESTISSUE-003**: A test file run on its own gets fresh issues that are unique within that run.
- **FR-TESTISSUE-004**: A test can use its fresh issue for several factory runs of the same scenario (a run and its resumption) and in its checks.
- **FR-TESTISSUE-005**: Every test in `tests/` that runs the factory on an issue takes that issue from the helpers; no test file gives a literal number as the issue of a factory run.
- **FR-TESTISSUE-006**: Every existing test keeps what it checks; the whole offline suite passes after the change.
- **FR-TESTISSUE-007**: The offline tests fail when a test file in `tests/` contains `factory run` followed by a literal number, or calls a test helper that runs the factory with a literal number as its issue.
- **FR-TESTISSUE-008**: That failure names each offending file and line and says to ask the test helpers for a fresh issue, naming how.
- **FR-TESTISSUE-009**: Numbers a test uses for anything other than the issue it runs the factory on, and non-numeric issue inputs, are not refused.
- **FR-TESTISSUE-010**: The README section on the factory's tests says how a test gets a fresh issue and that hand-picked issue numbers fail the offline tests.
- **FR-TESTISSUE-011**: `CHANGELOG.md` has an entry for the change.

## Acceptance criteria

- Two scenarios that both ran issue 60 → each gets its own fresh issue; both pass, whichever runs first.
- The whole offline suite → passes.
- A new test writes `factory run 70` → the offline tests fail, naming that file and line and saying to ask for a fresh issue.
- A test checks that `factory run abc` is refused → not flagged.
- Reading the README's test section → it says how to get a fresh issue.

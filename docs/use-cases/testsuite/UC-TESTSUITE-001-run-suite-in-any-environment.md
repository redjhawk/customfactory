# UC-TESTSUITE-001: Run the whole offline suite in any environment

## Actor

Developer, factory gate (inside a factory run on this repository), or CI.

## Preconditions

- The repository is checked out on `main`.
- `FACTORY_HOME` is unset, or set in the calling environment to the folder of another installed factory whose `config.sh` defines different editable paths, commands and tests.

## Main flow

1. The actor runs `tests/run.sh`.
2. The suite runs every test file, including those that build throw-away repositories (`static`, `gates`, `e2e`, `components`) and `node --test tests/*.test.mjs`.
3. Each factory command run in a throw-away repository loads that repository's own `.factory/config.sh`, whatever `FACTORY_HOME` the caller had.
4. Every case passes and `tests/run.sh` exits with status 0.

## Alternative and error flows

- A1. `FACTORY_HOME` is unset: same flow, same result.
- E1. A case fails for a real defect: its output names the failing case and `tests/run.sh` exits non-zero. A failure caused by the calling environment is not one of them.

## Postconditions

- The result is the same with and without `FACTORY_HOME` in the calling environment.
- No test case was removed or weakened.

## Covers

FR-TESTSUITE-001, FR-TESTSUITE-002

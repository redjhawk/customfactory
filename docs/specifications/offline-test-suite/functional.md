# Offline test suite: independent of the calling environment

## Purpose

The offline test suite of the agent factory must give the same result wherever it runs: on a developer's machine, in CI, and inside a factory run on this repository. Today it fails inside a factory run, because the factory's run exports `FACTORY_HOME` (the folder of the running factory's configuration) and the tests that build throw-away repositories then load this repository's own configuration instead of their fixture's. That blocks every issue of this repository at its gates (issue #64 is blocked).

## Actors

- **Developer**: runs the suite or one test file by hand.
- **Factory stage and gate**: runs the suite inside a factory run, where `FACTORY_HOME` is set to the factory copy of this repository.
- **CI**: runs the suite on pull requests.

## Scope

- The offline tests: `tests/run.sh`, each `tests/*.test.sh` run on its own, and `node --test tests/*.test.mjs`.
- The evaluation fixtures in `evals/` that build a throw-away repository and run the factory in it.

## Exclusions

- How the factory itself resolves `FACTORY_HOME` in real runs stays as it is: a set `FACTORY_HOME` still selects the configuration the factory loads (the workflows rely on it so that a change cannot rewrite its own pipeline).
- No test case is removed or weakened to make the suite pass; the behaviour the existing tests check stays checked.
- Other environment variables of the factory (`FACTORY_*`) are out of scope unless they cause the same failure.

## Behaviour

- **FR-TESTSUITE-001**: `tests/run.sh` exits with status 0 on `main` when `FACTORY_HOME` is unset.
- **FR-TESTSUITE-002**: `tests/run.sh` exits with status 0 on `main` when `FACTORY_HOME` is set in the calling environment to the folder of another installed factory whose `config.sh` defines different editable paths, commands and tests (as in a factory run on this repository).
- **FR-TESTSUITE-003**: Each test file that builds a throw-away repository (`tests/static.test.sh`, `tests/gates.test.sh`, `tests/e2e.test.sh`, `tests/components.test.sh`), run on its own with `bash tests/<name>.test.sh`, reports the same results with or without `FACTORY_HOME` set in the calling environment: every factory command it runs in a throw-away repository loads that repository's own `.factory/config.sh`.
- **FR-TESTSUITE-004**: An evaluation fixture in `evals/` that builds a throw-away repository loads that repository's own factory configuration, whether or not `FACTORY_HOME` is set in the calling environment; the evaluation runs that set `FACTORY_HOME` on purpose for the agent under test keep doing so.
- **FR-TESTSUITE-005**: A factory run (`factory run <issue>`, `factory repair <issue>`) started with `FACTORY_HOME` set still loads the configuration of that `FACTORY_HOME`, not the one next to the running script.

## Failure flows

- When a test fails, its output names the failing case as today; a failure caused by the environment is no longer one of them.

## Acceptance criteria

- With `FACTORY_HOME` pointing at this repository's own installed factory (as the workflow sets it), `tests/run.sh` passes with no failure in `static`, `gates`, `e2e` or `components` (FR-TESTSUITE-002, FR-TESTSUITE-003).
- The failures listed in issue #71 ("the config loads", "code agents edit only the configured paths", "the state reaches done", "every scenario's fixture builds", …) pass in that environment.
- With `FACTORY_HOME` unset, the suite still passes (FR-TESTSUITE-001), and a factory run started with `FACTORY_HOME` set still uses that configuration (FR-TESTSUITE-005).

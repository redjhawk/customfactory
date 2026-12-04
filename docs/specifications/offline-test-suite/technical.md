# Offline test suite: technical specification

Stack tiers: bash scripts (core/bin), Node supervisor, Markdown prompts and skills, offline tests, evals. Only tests and evals change.

## Cause

`load_config` (`core/bin/lib.sh:31`) keeps an exported `FACTORY_HOME`. In a factory run the workflow exports it (`.github/workflows/factory.yml:91`), so every throw-away repository built by a test loads this repository's `config.sh` instead of its own `.factory/config.sh`.

## Design

The factory's own behaviour is unchanged (FR-TESTSUITE-005 holds as is: a set `FACTORY_HOME` still selects the configuration). The tests isolate themselves from the caller's environment by unsetting the variable before they build anything.

| Tier | Change |
|---|---|
| Scripts (core/bin) | not affected: `load_config` stays as is; unsetting in the library would break FR-TESTSUITE-005 |
| Supervisor (Node) | not affected: its tests pass and read no `FACTORY_HOME` |
| Prompts and skills | not affected |
| Tests | `unset -v FACTORY_HOME` at the top (after `set`) of each file that builds a throw-away repository; `tests/run.sh` unsets it too for every nested file |
| Evals | `fixture_shop` unsets it before installing and loading the fixture's factory |

Details:

- Unset, not emptied: `${FACTORY_HOME:-...}` treats both alike, but unsetting matches `tests/placeholders.test.sh`. An empty exported value (TC-008) is covered by the same unset.
- The unset happens in the test's own process; the caller's shell is untouched (TC-015).
- Cases that set `FACTORY_HOME` on purpose keep doing so inside their own subshell or command prefix (`tests/components.test.sh:126`, `tests/gates.test.sh:128`, `run_repair` in `evals/lib.sh:195`). Unsetting at the top does not affect them.
- `factory_env` in `evals/lib.sh` is called by `fixture_shop` after the unset, so `load_config` derives `FACTORY_HOME` from `FACTORY_BIN` (the fixture's `.factory`). `run_repair` still sets `FACTORY_HOME` inline for the agent under test.
- No concurrency, persistence, migration or compatibility concern; no hard-to-undo change.

## Files to change

- `tests/run.sh`: `unset -v FACTORY_HOME` after `cd` (covers the whole suite).
- `tests/static.test.sh`, `tests/gates.test.sh`, `tests/e2e.test.sh`, `tests/components.test.sh`: `unset -v FACTORY_HOME` after `set -...` (single-file runs, FR-TESTSUITE-003). These are test files; the tests stage writes them.
- `evals/lib.sh`: `unset -v FACTORY_HOME` at the start of `fixture_shop` (FR-TESTSUITE-004).
- New `tests/environment.test.sh`, run by `tests/run.sh` only at the top level (guard: an environment marker, e.g. `FACTORY_TEST_NESTED=1`, exported by `tests/run.sh` before it runs the files and checked at the top of the new file, which then prints `skipped (nested)` and exits 0). It holds the cases that invoke `tests/run.sh` and the single files with a decoy `FACTORY_HOME`. `tests/run.sh` adds it to its file list, run last. It also covers the evals cases through `evals/lib.sh` with a stub agent.
- `CHANGELOG.md`: entry under the next patch release (tests no longer depend on `FACTORY_HOME`). `core/VERSION` follows the release rule of the project.

Test files are those matching `^tests/.*\.test\.(sh|mjs)$`. Nothing here needs a path outside the editable ones; no manual follow-up.

## Test files per TC

| TC | File |
|---|---|
| TC-001, TC-002, TC-003, TC-014, TC-015 | `tests/environment.test.sh` (nested guard) |
| TC-004 to TC-008 | `tests/environment.test.sh` (runs each of the four files alone with decoy, unset and empty `FACTORY_HOME`, compares result lines) |
| TC-009 | `tests/environment.test.sh` (fixture built under a decoy, `factory.sh`/`load_config` reports `<fixture>/.factory`) |
| TC-010, TC-011 | `tests/environment.test.sh` (sources `evals/lib.sh`, calls `fixture_shop` and `run_repair` with a stub agent) |
| TC-012, TC-013 | `tests/environment.test.sh` (two installed factories A and B, `load_config`, `repair.sh`, `factory run` with a stub agent) |

TC-014 uses a temporary copy of a test file in a temp folder, with a deliberately failing assertion; it never edits a tracked file.

## Requirements mapping

| TS | FR | Content |
|---|---|---|
| TS-TESTSUITE-001 | FR-TESTSUITE-001, FR-TESTSUITE-002 | `tests/run.sh` unsets `FACTORY_HOME`; the run exits 0 with it unset, decoy or real |
| TS-TESTSUITE-002 | FR-TESTSUITE-003 | the four throw-away-repository test files each unset it at the top |
| TS-TESTSUITE-003 | FR-TESTSUITE-004 | `fixture_shop` unsets it; `run_repair` keeps its explicit value |
| TS-TESTSUITE-004 | FR-TESTSUITE-005 | no change to `load_config`, `factory.sh` or `repair.sh`; proven by TC-012 and TC-013 |

## Errors

A missing `config.sh` in a set `FACTORY_HOME` still dies with `missing <folder>/config.sh` (TC-013). A real test failure is still printed as `FAIL <case>` and gives a non-zero exit (TC-014).

## Refactoring

None.

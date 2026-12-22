# Test cases: issue #135

Change: remove the pasted copy of the kill-mutants scenario and its byte-for-byte `cmp` test from `tests/testing-rules.test.sh`; keep the `--setup-only` check. All cases are in `tests/testing-rules.test.sh` (offline, run by `tests/run.sh`). No use cases apply (`no-use-cases.md`).

| TC | Covers | Level |
|---|---|---|
| TC-001 | FR-TESTRULES-010 | integration |
| TC-002 | FR-TESTRULES-010 | integration |
| TC-003 | FR-TESTRULES-010 | integration |

## TC-001: the kill-mutants scenario still builds with the updated skill

- **Covers**: FR-TESTRULES-010
- **Level**: integration (real `evals/run.sh`, real scenario file, real temporary workspace; no agent is called)
- **Given**: the repository as committed, with `skills/factory-testing-rules/SKILL.md` updated and `evals/scenarios/skill-testing-rules-kill-mutants/scenario.sh` as it is.
- **When**: the test runs `evals/run.sh --setup-only skill-testing-rules-kill-mutants`.
- **Then**: the command exits 0, and the test file reports the check named "TC-008 the kill-mutants scenario still builds with the updated skill" as passing.
- **Corner cases**: an unknown or renamed scenario name makes the command exit non-zero, so the check fails rather than passes vacuously; the check needs no Claude Code installed (it runs in CI).

## TC-002: the offline test holds no copy of the scenario and no byte comparison

- **Covers**: FR-TESTRULES-010
- **Level**: integration (the whole `bash tests/testing-rules.test.sh` run, plus a search of the test file)
- **Given**: `tests/testing-rules.test.sh` after the change.
- **When**: searching the file for `KILL_MUTANTS` and for a `cmp` against `evals/scenarios/skill-testing-rules-kill-mutants/scenario.sh`.
- **Then**: there are 0 matches for each, and no check named "the kill-mutants scenario is unchanged" exists; the file's output lists only the `--setup-only` TC-008 check for this scenario (one TC-008 line, not two).
- **Corner cases**: the other pasted fixtures in the file (store tests, `RECORDS_FIXTURE`, etc.) belong to other scenarios' helpers and stay; only the kill-mutants copy is removed. The rest of the file still passes with the same number of checks minus one.

## TC-003: editing the scenario without changing its behaviour leaves the offline tests green

- **Covers**: FR-TESTRULES-010
- **Level**: integration (real copy of the repository in a temporary directory, real `bash tests/testing-rules.test.sh`)
- **Given**: a temporary copy of the repository in which `evals/scenarios/skill-testing-rules-kill-mutants/scenario.sh` has a comment line added and a blank line inserted (behaviour unchanged).
- **When**: `bash tests/testing-rules.test.sh` runs in that copy.
- **Then**: it exits 0 and prints no failing check; the same run on the unedited copy gives the same result.
- **Corner cases**: a trailing-newline change or a reordered comment, which the old `cmp` would have rejected, is accepted. The contrasting case: a scenario edit that breaks `setup` (for example a syntax error in `scenario.sh`) makes the TC-008 `--setup-only` check fail, so the property that lasts is still guarded.

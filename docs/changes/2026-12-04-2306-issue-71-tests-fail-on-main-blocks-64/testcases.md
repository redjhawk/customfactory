# Test cases: offline suite independent of FACTORY_HOME (issue #71)

Test files live in `tests/*.test.sh`. A decoy factory is a folder with a `config.sh` that defines paths (`FACTORY_EDIT_PATHS` or the project's equivalent), commands and `project_tests` unlike the fixtures'. It is built under a temporary folder. Expected values are literals (exit status, the fixture's own paths, markers written by the decoy).

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-001 | FR-TESTSUITE-001, UC-TESTSUITE-001 | end-to-end (the real `tests/run.sh`) | Given `FACTORY_HOME` unset (`env -u FACTORY_HOME`). When `tests/run.sh` runs on the branch. Then exit status is 0 and the output holds no line starting `FAIL`. | Run twice in a row: same result (no leftover state). |
| TC-002 | FR-TESTSUITE-002, UC-TESTSUITE-001 | end-to-end | Given `FACTORY_HOME` set to a decoy installed factory whose `config.sh` has other edit paths (`decoy/**`), other commands (`Bash(decoy-run)`) and a `project_tests` that writes `decoy-ran` to a marker file. When `tests/run.sh` runs. Then exit status is 0, no output line starts with `FAIL`, and the marker file does not exist. | The decoy `config.sh` has a syntax that would die if sourced with the fixture's variables; `FACTORY_HOME` set to a folder without `config.sh` also passes (never read). |
| TC-003 | FR-TESTSUITE-002, UC-TESTSUITE-001 | end-to-end | Given `FACTORY_HOME` pointing at this repository's own factory folder (as `.github/workflows/factory.yml` sets it). When `tests/run.sh` runs. Then exit status 0, and the cases named in issue #71 ("the config loads", "code agents edit only the configured paths", "the state reaches done", "every scenario's fixture builds") print `ok`. | Output of `tests/run.sh` shows the `node --test` supervisor suite still with `fail 0`. |
| TC-004 | FR-TESTSUITE-003, UC-TESTSUITE-002 | integration (real git repos, real scripts) | Given the decoy `FACTORY_HOME`. When `bash tests/static.test.sh` runs alone. Then exit 0 and "every scenario's fixture builds" prints `ok`. | Same file with `FACTORY_HOME` unset prints the same `ok`/`FAIL` lines (compare the sorted result lines of both runs: identical). |
| TC-005 | FR-TESTSUITE-003, UC-TESTSUITE-002 | integration | Given the decoy `FACTORY_HOME`. When `bash tests/gates.test.sh` runs alone. Then exit 0; "code agents edit only the configured paths" and "code agents run only the configured commands" print `ok` (they see the fixture's paths, not `decoy/**`); "gate_red locks the tests when the suite fails" prints `ok`. | Result lines are identical with `FACTORY_HOME` unset. |
| TC-006 | FR-TESTSUITE-003, UC-TESTSUITE-002 | end-to-end (full pipeline in a throw-away repo, stubbed agent) | Given the decoy `FACTORY_HOME`. When `bash tests/e2e.test.sh` runs alone. Then exit 0, "the state reaches done" and "every stage left a commit" print `ok`, and the decoy marker is never written. | Every scenario of the file (not only the first) passes; result lines are identical with `FACTORY_HOME` unset. |
| TC-007 | FR-TESTSUITE-003, UC-TESTSUITE-002 | integration | Given the decoy `FACTORY_HOME`. When `bash tests/components.test.sh` runs alone. Then exit 0; "the config loads", "it is bound to server" and "the specification and contract PR is merged" print `ok`. | Result lines are identical with `FACTORY_HOME` unset; "a component without its function is an error" (which sets `FACTORY_HOME` itself inside its subshell) still prints `ok`. |
| TC-008 | FR-TESTSUITE-003, UC-TESTSUITE-002 | integration | Given `FACTORY_HOME` set to an exported-but-empty string (`FACTORY_HOME=`). When each of the four files runs alone. Then each exits 0. | Empty value is not the same as unset; it must not fall back to a wrong path. |
| TC-009 | FR-TESTSUITE-003, UC-TESTSUITE-002 | integration | Given a fixture repository built by a test file with the decoy `FACTORY_HOME` set. When a factory command (`load_config` through `factory.sh`) runs there. Then it reports the fixture's own `FACTORY_HOME` (`<fixture>/.factory`), not the decoy path. | Both a flat `config.sh` fixture and a components fixture. |
| TC-010 | FR-TESTSUITE-004, UC-TESTSUITE-003 | integration (real eval fixture builder, no agent) | Given the decoy `FACTORY_HOME` in the environment. When an eval fixture is built (`fixture_shop` / `factory_env` of `evals/lib.sh`) and a factory command that loads configuration runs in it, with the agent stubbed. Then the configuration loaded is the fixture's `.factory/config.sh`: the editable paths and commands equal the fixture's literals, and the decoy marker is absent. | Same result with `FACTORY_HOME` unset. A pipeline-level scenario (`pipeline_stub`) is covered too. |
| TC-011 | FR-TESTSUITE-004, UC-TESTSUITE-003 (A1) | integration | Given an eval that sets `FACTORY_HOME` on purpose (`run_repair` sets `FACTORY_HOME="$EVAL_RUN_DIR/factory-copy"`). When it runs with a stub agent and the decoy `FACTORY_HOME` in the caller's environment. Then the stub agent sees `FACTORY_HOME` equal to `<run dir>/factory-copy`, not the decoy. | Without any `FACTORY_HOME` in the caller, the agent still sees the factory-copy value. |
| TC-012 | FR-TESTSUITE-005, UC-TESTSUITE-004 | integration (real `factory.sh` / `lib.sh`) | Given two installed factories A (next to the running script) and B (another folder), with different `config.sh` (distinct `FACTORY_BASE_BRANCH` literals `branch-a` and `branch-b`). When `FACTORY_HOME=B` and the script of A loads the config (`load_config`). Then the loaded `FACTORY_BASE_BRANCH` is `branch-b`. | `FACTORY_HOME` unset loads `branch-a` (the one next to the script). |
| TC-013 | FR-TESTSUITE-005, UC-TESTSUITE-004 | integration | Given the same two factories and a throw-away repository. When `factory repair <issue>` (`repair.sh`) runs with `FACTORY_HOME=B` and a stub agent. Then the repair loads B's configuration (its literal editable paths appear in the agent's allowed tools) and not A's. | `factory run <issue>` with the same setup: same outcome. `FACTORY_HOME` pointing to a folder without `config.sh` fails with the message `missing <folder>/config.sh`, non-zero exit. |
| TC-014 | FR-TESTSUITE-001, FR-TESTSUITE-002, UC-TESTSUITE-001 | integration | Given the suite run by a factory stage (gate) with `FACTORY_HOME` set and a test failing for a real reason (a deliberately broken fixture assertion in a temporary copy of a test file). When `tests/run.sh` runs. Then it exits non-zero and the output names the failing case as `FAIL <case name>`. | Proves the fix did not hide failures: a real failure is still reported with its case name (spec failure flow). |
| TC-015 | FR-TESTSUITE-001, UC-TESTSUITE-001 | integration | Given a decoy `FACTORY_HOME` and the unmodified `tests/*.test.sh`. When `tests/run.sh` finishes. Then the caller's environment is unchanged by the run (the shell that launched it still has `FACTORY_HOME` equal to the decoy path) and the number of `ok` cases per file is not lower than with `FACTORY_HOME` unset (no case removed or weakened). | Count compared between the two runs, as a literal comparison of the two totals. |

## Coverage

| Requirement | Cases |
|---|---|
| FR-TESTSUITE-001 | TC-001, TC-014, TC-015 |
| FR-TESTSUITE-002 | TC-002, TC-003, TC-014 |
| FR-TESTSUITE-003 | TC-004, TC-005, TC-006, TC-007, TC-008, TC-009 |
| FR-TESTSUITE-004 | TC-010, TC-011 |
| FR-TESTSUITE-005 | TC-012, TC-013 |

| Use case | Cases |
|---|---|
| UC-TESTSUITE-001 | TC-001, TC-002, TC-003, TC-014, TC-015 |
| UC-TESTSUITE-002 | TC-004 to TC-009 |
| UC-TESTSUITE-003 | TC-010, TC-011 |
| UC-TESTSUITE-004 | TC-012, TC-013 |

Flows: the suite flow (TC-002, TC-003), the single-file flow (TC-006), the evaluation flow (TC-010) and the factory-run flow (TC-013) each have an integration or end-to-end case.

TC-001 to TC-003 and TC-014 and TC-015 invoke `tests/run.sh` itself and need a guard against recursion (an environment marker that makes the nested run skip them). They belong in a file the suite runs only at the top level, for example `tests/environment.test.sh`.

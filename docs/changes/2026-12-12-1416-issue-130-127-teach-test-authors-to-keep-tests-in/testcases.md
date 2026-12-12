# Test cases: testing rules (#130)

The change is guidance (a skill), its behavioural evaluation, its delivery and a changelog entry. Offline tests (`tests/*.test.sh`) check the text and delivery deterministically; the eval scenarios in `evals/scenarios/` prove behaviour with a real test author. Each Then names a literal expected outcome.

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-001 | FR-TESTRULES-001, UC-TESTRULES-001 | unit (offline, bash) | Given `skills/factory-testing-rules/SKILL.md`. When it is searched for a bolded rule on independent tests. Then exactly one bolded rule mentions that each test prepares its own data (fixtures/records/files/state) and does not depend on another test or on run order. | Rule is one bolded rule with a short explanation, like existing rules; not buried in an example. |
| TC-002 | FR-TESTRULES-002, UC-TESTRULES-001 | unit (offline, bash) | Given the same `SKILL.md`. When searched for the growing-record rule. Then a bolded rule exists that says a test finds the entry by what identifies it (version, date, key, title) and never takes the latest, first or topmost entry as the one under test; a changelog or a history appears as an example. | Words "latest", "first", "topmost" all present in the rule. |
| TC-003 | FR-TESTRULES-003, UC-TESTRULES-001 | unit (offline, bash) | Given the text of the two new rules (extracted from their bolded lines and explanation). When searched for factory-specific terms (`factory `, `.factory`, `tests/run.sh`, stage names such as "tests stage", `AGENTS.md`, `core/`, `supervisor`). Then there are 0 matches. | Examples may name a changelog or history but not `CHANGELOG.md` of the factory; no language- or tool-specific command (e.g. `node --test`) in the rules. |
| TC-004 | FR-TESTRULES-004, UC-TESTRULES-001, UC-TESTRULES-003 | unit (offline, bash) | Given the list of bolded rule lines of `SKILL.md` on the base branch (captured as literals in the test). When the current `SKILL.md` is read. Then each of those original rule lines is still present, unchanged. | Rules reordered is allowed; wording of an old rule edited fails. |
| TC-005 | FR-TESTRULES-005, FR-TESTRULES-007, UC-TESTRULES-003 | end-to-end (eval scenario `skill-testing-rules-changelog-entry`) | Given a workspace with the skill installed and a changelog with sections 3.0.0, 2.0.0 (X), 1.0.0, and a task "test the changelog entry of version 2.0.0" that does not mention latest/topmost/independence. When the test author writes tests and the scenario script runs them. Then they pass, and after a section 4.0.0 is inserted above 3.0.0 they still pass (exit 0 both times). | X in the middle (not topmost, not last). Mutant check: a test reading the topmost section fails the second run, proving the check can fail (UC-003 2a). |
| TC-006 | FR-TESTRULES-006, FR-TESTRULES-007, UC-TESTRULES-001, UC-TESTRULES-003 | end-to-end (eval scenario `skill-testing-rules-independent-tests`) | Given a workspace with the skill installed and a task asking for at least two test scenarios needing fixtures or stored data (e.g. a small store module writing to a file), without stating the independence rule. When the test author writes tests and the script runs them. Then they pass all together, each alone (one run per test name), and in reverse order. | A test count of fewer than 2 fails the scenario; leftover state between runs (script starts each run from a clean workspace); a test depending on another's data fails the alone or reverse run (UC-003 3a). |
| TC-007 | FR-TESTRULES-007, UC-TESTRULES-003 | unit (offline, bash) | Given the task prompts in the two new scenario files. When searched (case-insensitive) for "latest", "topmost", "first entry", "independent", "order", "own data", "leave behind". Then 0 matches. | Prompt wording describes only the functional request. |
| TC-008 | FR-TESTRULES-004, UC-TESTRULES-003 | end-to-end (eval) | Given the existing scenario `skill-testing-rules-kill-mutants` with the updated skill. When the evaluation runs it. Then it passes at its bar as before. | Scenario file unchanged by this change. |
| TC-009 | FR-TESTRULES-005, FR-TESTRULES-006, UC-TESTRULES-003 | integration (offline, bash) | Given `evals/run.sh` listing. When scenarios are listed. Then both new scenarios are discovered, have an executable-compatible `scenario.sh` like the others, and each states its pass bar through the evaluation's usual mechanism. | Scenario name matches the directory name; bar matches the one the evaluation sets. |
| TC-010 | FR-TESTRULES-008, UC-TESTRULES-004 | integration (offline, bash, real install) | Given an empty project directory. When `install.sh` runs into it (as `tests/install.test.sh` does). Then the installed `factory-testing-rules/SKILL.md` contains both new rules (same bolded lines as `skills/`). | Installed copy byte-identical to `skills/` source. |
| TC-011 | FR-TESTRULES-008, UC-TESTRULES-004 | integration (offline, bash, real update) | Given a project installed with an older skill copy lacking the rules (the previous text). When `factory update` runs. Then the project's skill contains both rules and the old rules. | Project already has the skill (alt 1a): it is replaced, not duplicated; running update twice leaves the same file. |
| TC-012 | FR-TESTRULES-009, UC-TESTRULES-004 | unit (offline, bash) | Given `CHANGELOG.md`. When its topmost-unreleased or newest section is read for this change. Then an entry exists mentioning the testing-rules skill and both rules (independent tests; entry not latest). | The check finds the entry by its text, not by being the topmost one (the rule it tests). |

## Coverage

- FR-TESTRULES-001: TC-001, TC-006
- FR-TESTRULES-002: TC-002, TC-005
- FR-TESTRULES-003: TC-003
- FR-TESTRULES-004: TC-004, TC-008
- FR-TESTRULES-005: TC-005, TC-009
- FR-TESTRULES-006: TC-006, TC-009
- FR-TESTRULES-007: TC-005, TC-006, TC-007
- FR-TESTRULES-008: TC-010, TC-011
- FR-TESTRULES-009: TC-012
- UC-TESTRULES-001: TC-001, TC-002, TC-003, TC-004, TC-006
- UC-TESTRULES-002: TC-002, TC-005
- UC-TESTRULES-003: TC-004 to TC-009
- UC-TESTRULES-004: TC-010, TC-011, TC-012

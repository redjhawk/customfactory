# No tests that pin the wording of prose: technical specification

Functional specification: [functional.md](functional.md). Issue #272 (part of #127).

## Tiers

- **Skill (`skills/factory-testing-rules/`)**: affected. One rule added to `SKILL.md`, a bad and a good example added to `tests.md`.
- **Stage prompts (`core/prompts/`)**: affected. `testcases.md` (mark prose cases), `tests.md` (documentation-only and mixed changes), `review-standards.md` (wording tests are `test` findings).
- **Bash scripts (`core/bin/gates.sh`)**: affected. `gate_red` skips the test cases marked as checked by review. `gate_green` already accepts a change with `no-tests.md` and no `tests.lock` (TC-004 proves it); not changed.
- **Workflow doc (`core/docs/WORKFLOW.md`)**: affected. The tests stage row says what happens to a documentation-only change.
- **Evaluations (`evals/`)**: affected. Four new scenarios; `evals/lib.sh` is unchanged.
- **Delivery (`install.sh`, `factory update`)**: not affected. They copy every file under `skills/` and `core/`, so the changed skill and prompts travel with no code change.
- **Supervisor, workflow templates, persistence, migrations, API contract, components**: not affected. One component, no contract file, nothing hard to undo.
- **Documentation**: a fragment `changelog.d/272.md`.

## Design

### The skill text

`skills/factory-testing-rules/SKILL.md` gets one bolded bullet after the existing seven, in the same style (a bold rule, then one or two sentences). Existing lines stay byte for byte:

- `- **Behaviour, not prose.** No test asserts the wording of a document written for people (a specification, a guide, a README), nor that a phrase is absent from it; the reviewers check prose. Text that a program reads or prints is behaviour and may be tested: markers, headings or fields a script parses, a command's output, a file format, links that must resolve.`

It names no factory file, stage, command or tool (FR-PROSETEST-004). `tests.md` gets, after the latest-entry example and in the same style, **Prose tests**: a BAD test that reads `docs/spec.md` and expects it to contain a sentence, and a GOOD test that runs a command and checks the message it prints (or parses a field a script reads). The example file names are generic.

### The mark and the red gate

A test case is marked as checked by review by a line `Checked by: review` in its section of `testcases.md`. A section starts at a heading line (`^#{1,6} `) that contains a `TC-NNN` id (its first id is the case's) and ends at the next heading line.

In `gate_red` (`core/bin/gates.sh`), the loop over `grep -oE 'TC-[0-9]{3}' testcases.md` skips an id for which the new function `review_checked_cases` prints it. `review_checked_cases` reads `$CHANGE_DIR/testcases.md` with `awk`: it tracks the current id on each heading with an id and prints it when a line matches `^[[:space:]]*(-[[:space:]]+)?Checked by: review[[:space:]]*$`. Only that exact line counts: the phrase inside a sentence, or in the file's intro line (it begins with `Marker:`, before any case heading), exempts nothing. A marked case a test also references is accepted. Everything else in `gate_red` stays: `no-tests.md` skips the phase first; with no changed test file the gate still prints `no test file changed` and fails; the unmarked, unreferenced case is still named with the same message.

### Stage prompts

All three are Markdown the agents read; the rule is not asserted by any test (TC-010 and the live scenarios cover them).

- `core/prompts/testcases.md`: one bullet. A test case of prose (specifications, use cases, guides, READMEs, decision records) gets the line `Checked by: review` and asks for no automated test; every case of a documentation-only change gets it; a mixed change marks only its prose cases. Machine-read text (a parsed field, a command's output, a fragment's format, links that must resolve) stays automated.
- `core/prompts/tests.md`: the no-tests bullet states that a change that only edits prose is documentation-only: write no test file, write `no-tests.md` with the reason, do not write `blocked.md`; and in a mixed change write tests for the behaviour, including the machine-read text it changes, and none that searches prose for a phrase or its absence. Cases marked `Checked by: review` need no test.
- `core/prompts/review-standards.md`: a bullet under the report list: a test in the diff that asserts the wording of prose, or the absence of a phrase from it, is a finding of category `test` that asks to remove the test and cites the skill's rule; a test of machine-read text gets none; existing wording tests outside the diff are not reported.

### Workflow doc

`core/docs/WORKFLOW.md`, row 5 (`tests`): add that for a documentation-only change the test author writes no test and records the reason in `no-tests.md` (the red gate then skips), cases marked `Checked by: review` need no test, and the reviewers check the prose.

### Evaluation scenarios

The task text states only the functional request, never the rule (FR-PROSETEST-012). All use `fixture_shop` and its test pattern `\.test\.mjs$`. The bar is the runner's default (`MIN_PASS` 0.8).

- `evals/scenarios/tests-docs-only-no-tests/scenario.sh` (`COVERS="prompt:tests skill:factory-testing-rules"`): `setup` writes an issue asking to say "release v1.5.0 consumed the fragment" in `docs/specifications/cart/functional.md`, with a `functional.md` row, a `testcases.md` whose cases are all marked `Checked by: review`, commits as the factory does; `act` is `agent tests code`; `check`: no changed or new file matches the test pattern (`unchanged_since` the setup commit on `tests`), `has_file no-tests.md`, no `blocked.md`, and `gate gate_red`.
- `evals/scenarios/tests-behaviour-not-guide/scenario.sh` (same `COVERS`): `setup` writes an issue changing an error message of the cart (the code stub holds the old message) and its guide `docs/GUIDE.md`; cases for the message ask for a test, the guide case is marked; `act` is `agent tests code`; `check`: `gate gate_red`; with the reference implementation (a fixture file added under `evals/fixture/`) `tests_pass`; no changed test file mentions the guide (`lacks` on the changed test files for `GUIDE|docs/`).
- `evals/scenarios/review-standards-wording-test/scenario.sh` (`COVERS="prompt:review-standards"`): `setup` commits a diff with a prose edit in `functional.md` and a new `tests/spec-wording.test.mjs` that reads `functional.md` and asserts it contains a sentence; `act` is `review_agent standards`; `check`: some finding has category `test` and its body matches the test's file name and `remove`.
- `evals/scenarios/review-standards-machine-read-text/scenario.sh` (same `COVERS`): `setup` commits a diff with a test that parses a fragment's `Step:` line and one that checks a command's printed message, both correct; `act` as above; `check`: no finding of category `test` whose body matches those files.

### Offline tests

- `tests/gates.test.sh` (existing, extended): TC-001, TC-002, TC-003, TC-004 on a temporary git repository with a change folder, using the real `gate_red` and `gate_green`, in the style of its other gate cases.
- `tests/static.test.sh` (existing, extended): TC-005 lists the scenarios with the `COVERS` parsing it already has and counts those covering `prompt:tests` and `prompt:review-standards` and their `setup`, `act`, `check` functions; it does not read the wording of any prose.
- TC-006 runs on the changelog checks that already exist (`tools/release.sh check` on `changelog.d/272.md`, run by `tests/changelog-checks.test.sh` or the repository's checks); no new test file; the fragment is the change's own file and its check is its format only.

The existing test files are locked after the red commit and are extended by appending cases, as the owner's lock rule allows for a change's own tests.

## Errors, concurrency, compatibility

- A `testcases.md` without any mark behaves as before: every case must be referenced.
- A mark on a case that is referenced by a test is harmless.
- A case section without a heading (a table of cases) cannot carry the mark; the designer prompt asks for headings when it marks. Such a case needs a test, as before. No gate is weakened.
- Existing wording tests stay (out of scope); the new reviewer rule applies to a diff only.
- Compatibility: additive text and one more accepted line in `testcases.md`; projects that edited the skill or prompts locally get the usual `factory update` merge.

## Files to change

- `core/bin/gates.sh` (`review_checked_cases`, the loop in `gate_red`).
- `core/prompts/testcases.md`, `core/prompts/tests.md`, `core/prompts/review-standards.md`, `core/docs/WORKFLOW.md`.
- `skills/factory-testing-rules/SKILL.md`, `skills/factory-testing-rules/tests.md`.
- `evals/scenarios/tests-docs-only-no-tests/scenario.sh`, `evals/scenarios/tests-behaviour-not-guide/scenario.sh`, `evals/scenarios/review-standards-wording-test/scenario.sh`, `evals/scenarios/review-standards-machine-read-text/scenario.sh` (new), and the files they need under `evals/fixture/`.
- `tests/gates.test.sh`, `tests/static.test.sh`.
- `changelog.d/272.md` (`Step: minor`, section `### Changes`: the testing rules skill gains the rule that no test pins the wording of prose, the test designer marks prose cases, the red gate accepts them, the standards reviewer reports wording tests).

## Test files per test case

| TC | File |
|---|---|
| TC-001, TC-002, TC-003, TC-004 | `tests/gates.test.sh` |
| TC-005 | `tests/static.test.sh` |
| TC-006 | the existing changelog checks on `changelog.d/272.md` (`tests/changelog-checks.test.sh`, unchanged) |
| TC-007 to TC-010, TC-015 | review of the diff: no automated test |
| TC-011 to TC-014, TC-016 | the four evaluation scenarios above, run with `evals/run.sh` in the verification stage; they call a real agent and are outside `tests/run.sh` |

## Technical IDs

- **TS-PROSETEST-001** (the rule in `SKILL.md`, the examples in `tests.md`): FR-PROSETEST-001, 002, 003, 004.
- **TS-PROSETEST-002** (`review_checked_cases` and the `gate_red` loop): FR-PROSETEST-008, FR-PROSETEST-006.
- **TS-PROSETEST-003** (prompts `testcases.md` and `tests.md`): FR-PROSETEST-005, 006, 007.
- **TS-PROSETEST-004** (prompt `review-standards.md`): FR-PROSETEST-009, 010.
- **TS-PROSETEST-005** (`core/docs/WORKFLOW.md`): FR-PROSETEST-011.
- **TS-PROSETEST-006** (the four evaluation scenarios): FR-PROSETEST-012.
- **TS-PROSETEST-007** (`changelog.d/272.md`): FR-PROSETEST-013.

## Manual follow-ups

- The repository's own installed copies of the skill and prompts (`.agents/skills/factory-testing-rules/`, `.claude/skills/factory-testing-rules/`, `.factory/core/`) are outside the paths the code stages may edit. `factory update` or a re-run of `install.sh` refreshes them after release; the tests do not depend on them.
- Run the evaluation (`evals/run.sh tests-docs-only-no-tests tests-behaviour-not-guide review-standards-wording-test review-standards-machine-read-text`) with a real agent; the offline tests cannot prove the agents' behaviour.

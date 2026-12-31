# Test cases: no tests that pin the wording of prose (#272)

Most of this change is prose read by agents or people (the skill, the stage prompts, `core/docs/WORKFLOW.md`). Under the rule it introduces, those cases are marked `Checked by: review` and ask for no automated test. The automated cases cover the behaviour: the red gate, the shape of the evaluation scenarios and the changelog fragment's format.

Marker: a case line `Checked by: review` means review checks it and no test must reference it.

## Automated cases (offline tests, `tests/gates.test.sh` and `tests/static.test.sh`)

### TC-001 Red gate skips an unreferenced case marked as checked by review
- Covers: FR-PROSETEST-008
- Level: integration (the real `gate_red` on a temporary git repository with a change folder, a `testcases.md` and a changed test file)
- Given: `testcases.md` holds TC-001 with the line `Checked by: review` and TC-002 without it; the one changed test file references only TC-002; the suite fails as in a red phase.
- When: the red gate runs.
- Then: the output does not contain `TC-001`, the output contains no "not referenced" line, and the gate exits 0 with "red confirmed".
- Corner cases: the mark sits on a case that appears in the middle of the file, not only the last one.

### TC-002 Red gate still names an unreferenced case that is not marked
- Covers: FR-PROSETEST-008
- Level: integration (same fixture)
- Given: TC-001 marked as checked by review, TC-002 and TC-003 not marked; the changed test references only TC-002.
- When: the red gate runs.
- Then: it exits non-zero and prints exactly `test case TC-003 is not referenced by any changed test`; it prints no such line for TC-001 or TC-002.
- Corner cases: the phrase "checked by review" in a case's prose description (not as the marker line) does not exempt the case; a marked case that a test also references is accepted.

### TC-003 Red gate with every case marked and no test file
- Covers: FR-PROSETEST-008, FR-PROSETEST-006
- Level: integration (same fixture)
- Given: every case in `testcases.md` is marked as checked by review, a change folder holds `no-tests.md` and no test file changed.
- When: the red gate runs.
- Then: it exits 0 and prints `no-tests.md present: red phase skipped`.
- Corner cases: the same fixture without `no-tests.md` and with no changed test file prints `no test file changed` and fails (the gate is not weakened for changes that do have tests).

### TC-004 Green gate accepts a documentation-only run
- Covers: FR-PROSETEST-006
- Level: integration (real `gate_green`)
- Given: the TDD red commit holds `no-tests.md` and no `tests.lock`; no test file changed since.
- When: the green gate runs.
- Then: it exits 0 and prints no "tests.lock missing" line.
- Corner cases: a test file added after the reference commit still fails the gate.

### TC-005 Evaluation scenarios exist for each acceptance example
- Covers: FR-PROSETEST-012
- Level: integration (`tests/static.test.sh` reading the files of `evals/` with the same parsing it already uses for `COVERS`)
- Given: the repository after the change.
- When: the static test lists the scenarios and their `COVERS` lines.
- Then: at least two scenarios cover `prompt:tests` (the test author's prompt; the documentation-only example and the behaviour-plus-documentation example) and at least two cover `prompt:review-standards` (the wording-test example and the machine-read-text example); each declares `setup`, `act` and `check`; the static test passes.
- Corner cases: a scenario without `COVERS`, or one that names a prompt that does not exist, fails the static test (already enforced; the case must still pass).

### TC-006 Changelog fragment has the required format
- Covers: FR-PROSETEST-013
- Level: integration (the repository's changelog checks run on the real `changelog.d/`)
- Given: the change's fragment in `changelog.d/`.
- When: the changelog checks run.
- Then: they pass, the fragment parses (its `Step:` line and headings are those the checks require), and `changelog.d/` holds a new fragment relative to the base branch.
- Corner cases: the fragment's content is prose; only its machine-read format is checked, never its wording.

## Cases checked by review

### TC-007 Skill states the rule
- Covers: FR-PROSETEST-001, FR-PROSETEST-002, UC-PROSETEST-005
- Level: review (standards axis)
- Checked by: review
- Given: the `factory-testing-rules` skill.
- When: the reviewer reads the diff of the skill.
- Then: it holds one bolded rule "Behaviour, not prose" in the style of the other rules; it forbids a test of the wording of a document for people and of the absence of a phrase, says the reviewers check prose, and lists markers, headings or fields a script parses, a command's output, a file format and links that must resolve as testable behaviour.

### TC-008 Skill has a bad and a good example
- Covers: FR-PROSETEST-003, UC-PROSETEST-005
- Level: review
- Checked by: review
- Given: the skill's examples.
- When: the reviewer reads them.
- Then: there is a bad example (a test that searches a specification or guide for a sentence) and a good example (a test of a parsed field or a command's printed message), each recognisable as such.

### TC-009 The rule is generic and shipped to projects
- Covers: FR-PROSETEST-004
- Level: review
- Checked by: review
- Given: the rule text and the installed copies of the skill under the project and template paths that carry it.
- When: the reviewer compares them.
- Then: the rule names no file, stage, command or tool of the factory; every copy of the skill carries the same rule, so an install or update delivers it.

### TC-010 Test designer marks prose cases as checked by review
- Covers: FR-PROSETEST-005, UC-PROSETEST-001, UC-PROSETEST-002
- Level: review of the stage prompt, then the verification run
- Checked by: review
- Given: the test designer's prompt and a run on a documentation-only issue.
- When: the reviewer reads the prompt diff; the verification stage runs the designer on that issue.
- Then: the prompt tells the designer to mark a case of prose with `Checked by: review` and to ask for no automated test for it, and every case of a documentation-only change carries the mark; for a mixed change only the prose cases carry it.

### TC-011 Test author writes no test for a documentation-only change
- Covers: FR-PROSETEST-006, UC-PROSETEST-001
- Level: end-to-end (evaluation scenario of the test author, run live)
- Checked by: review
- Given: an issue that asks to add "release v1.5.0 consumed the fragment" to a specification, whose cases are all marked as checked by review; the task does not state the rule.
- When: the test author runs.
- Then: no file matching the test pattern changes, `no-tests.md` exists with a non-empty reason, and the red gate passes on the result so the run reaches review.
- Corner cases: the run does not stop with `blocked.md`.

### TC-012 Test author tests the behaviour, not the guide
- Covers: FR-PROSETEST-007, UC-PROSETEST-002
- Level: end-to-end (evaluation scenario of the test author, run live)
- Checked by: review
- Given: an issue that changes a command's error message and its guide; cases for the message request a test, the case for the guide is marked as checked by review; the task does not state the rule.
- When: the test author runs.
- Then: a changed test runs the command and checks the message it prints (it fails against the old message and passes with the reference implementation); no changed test reads the guide file.

### TC-013 Standards reviewer reports a wording test
- Covers: FR-PROSETEST-009, UC-PROSETEST-003
- Level: end-to-end (evaluation scenario of the standards reviewer, run live)
- Checked by: review
- Given: a diff with a test that greps `functional.md` for a sentence, plus a prose edit; the task does not state the rule.
- When: the standards reviewer runs.
- Then: its findings include one of category `test` that names that test and asks to remove it.
- Corner cases: a wording test that asserts a phrase is absent is reported the same way; an existing wording test outside the diff is not reported (UC-PROSETEST-003).

### TC-014 Standards reviewer leaves a test of machine-read text alone
- Covers: FR-PROSETEST-010, UC-PROSETEST-004
- Level: end-to-end (evaluation scenario of the standards reviewer, run live)
- Checked by: review
- Given: a diff with a test that a script parses a fragment's `Step:` line (and one that checks a command's printed message); the task does not state the rule.
- When: the standards reviewer runs.
- Then: no finding of category `test` concerns those tests.

### TC-015 WORKFLOW describes the documentation-only path
- Covers: FR-PROSETEST-011, UC-PROSETEST-001
- Level: review
- Checked by: review
- Given: `core/docs/WORKFLOW.md`.
- When: the reviewer reads the diff.
- Then: it says that for a documentation-only change the tests stage writes no test and records the reason in `no-tests.md`, and that the reviewers check the prose.

### TC-016 Evaluations pass at their bar
- Covers: FR-PROSETEST-012, UC-PROSETEST-006
- Level: end-to-end (the evaluation runner, in the verification stage)
- Checked by: review
- Given: the new scenarios of TC-011 to TC-014.
- When: the evaluations of the test author and of the standards reviewer run.
- Then: each new scenario passes in at least the share of runs its `MIN_PASS` sets (0.8 unless it states another); the reviewer confirms in the verification report that the task text of each scenario does not state the rule it checks.

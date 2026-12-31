# No tests that pin the wording of prose

## Purpose

A change that only rewords documentation for people got hundreds of lines of tests searching those documents for literal phrases. The test files are locked after the TDD red commit, so later changes to the same documents or test file stopped with `merge-conflict` and needed the owner. The factory must write no test that pins the wording of prose, in any project: prose is checked by the reviewers, and only text a program reads is tested. Use case of request #127.

## Actors

- **Test designer**: the agent that writes the test cases of a change (`testcases.md`).
- **Test author**: the agent that writes the automated tests (TDD red), or a person following the `factory-testing-rules` skill.
- **Standards reviewer**: the independent reviewer of the standards axis.
- **Owner**: reads the outcome of a run; installs or updates the factory in a project.

## Definitions

- **Prose**: text written for people to read: specifications, use cases, guides, READMEs, decision records, comments in documentation. Its wording is not behaviour.
- **Machine-read text**: text that a program reads or produces, which is behaviour: markers, headings or fields a script parses (such as a changelog fragment's `Step:` line or section headings), a command's output and messages, a changelog fragment's format, links that must resolve.
- **Wording test**: an automated test that asserts that a piece of prose contains a given phrase, or that a phrase is absent from it.
- **Documentation-only change**: a change whose diff edits only prose (and its changelog fragment), with no behaviour of a program.

## Scope

- The `factory-testing-rules` skill, as shipped in `skills/` and as installed into projects.
- The stage prompts of the test designer, the test author and the standards reviewer.
- The red gate's handling of test cases that review checks.
- `core/docs/WORKFLOW.md`: what the tests stage does with a documentation-only change.
- The evaluations of the test author and of the standards reviewer.
- A changelog fragment in `changelog.d/`.

## Exclusions

- Removing or editing the wording tests that already exist in this repository or in any project: a later change.
- Merging changed lines of locked test files automatically.
- Identifiers that two changes choose at the same time: a sibling use case of #127.
- Any check of prose by a script (spelling, style, phrase lists).

## Behaviour

### The rule

The `factory-testing-rules` skill states, in the style of its other rules (one bolded rule with a short explanation):

- **Behaviour, not prose.** No test asserts the wording of a document written for people, nor that a phrase is absent from it; the reviewers check prose. Text that a program reads or prints is behaviour and may be tested: markers, headings or fields a script parses, a command's output, a file format, links that must resolve.

The skill's examples give one bad example (a test that searches a specification or guide for a sentence) and one good example (a test that checks a parsed field or a command's printed message). The rule names no factory file, stage, command or tool: it holds for every project and language.

### Documentation-only change

- The test cases say that review checks each one: each test case of the change is marked as checked by review, and none asks for an automated test.
- The test author writes no test file and writes `no-tests.md` with the reason (the change edits only prose).
- The run goes on to implementation and review as for any `no-tests.md` change; no gate asks for a test.

### Change with behaviour and documentation

- The test cases of its behaviour ask for automated tests as before; the test cases of its prose, when there are any, are marked as checked by review.
- The test author writes tests for the behaviour only, including any machine-read text the change modifies (a command's message, a parsed field), and none that searches the prose.
- The red gate demands an automated test only for test cases not marked as checked by review: a test case marked as checked by review that no test references does not fail it.

### Review

- The standards reviewer reports each test in the diff that asserts the wording of prose, or the absence of a phrase from it, as a finding of category `test` that asks to remove the test, citing the skill's rule.
- A test that checks machine-read text (a script parses a fragment's `Step:` line, a command prints a message) gets no such finding.
- Existing wording tests outside the diff are not reported.

## Failure flows

- A test author who writes a wording test → the standards review has a `test` finding on it, and triage sends it back as for any test finding.
- A test case not marked as checked by review and referenced by no changed test → the red gate fails naming it, as before.

## Requirements

- **FR-PROSETEST-001**: The `factory-testing-rules` skill states that no test asserts the wording of a document written for people, nor that a phrase is absent from it, and that the reviewers check prose.
- **FR-PROSETEST-002**: The skill states that text a program reads or prints (markers, headings or fields a script parses, a command's output, a file format, links that must resolve) is behaviour and may be tested.
- **FR-PROSETEST-003**: The skill's examples include a bad example of a test that searches a document for a sentence and a good example of a test of machine-read text.
- **FR-PROSETEST-004**: The rule names no factory-specific file, stage, command or tool; projects that install or update the factory get it in the skill.
- **FR-PROSETEST-005**: The test designer marks a test case of prose as checked by review, and asks for no automated test for it; for a documentation-only change, every test case is so marked.
- **FR-PROSETEST-006**: For a documentation-only change, the test author changes no test file and writes `no-tests.md` giving the reason, and the run reaches review.
- **FR-PROSETEST-007**: For a change with behaviour and documentation, the test author's tests check the behaviour, including the machine-read text it changes, and none searches the prose.
- **FR-PROSETEST-008**: The red gate does not fail for a test case marked as checked by review that no changed test references; it still fails, naming it, for any other test case no changed test references.
- **FR-PROSETEST-009**: The standards reviewer reports a test in the diff that asserts the wording of prose, or the absence of a phrase from it, as a finding of category `test` that asks to remove it.
- **FR-PROSETEST-010**: The standards reviewer makes no such finding on a test of machine-read text.
- **FR-PROSETEST-011**: `core/docs/WORKFLOW.md` says that for a documentation-only change the tests stage writes no test and records the reason in `no-tests.md`, and that the reviewers check the prose.
- **FR-PROSETEST-012**: The evaluations of the test author and of the standards reviewer have a scenario for each acceptance example below, and each passes at the bar the evaluation sets; the task given to the agent does not state the rule the scenario checks.
- **FR-PROSETEST-013**: A changelog fragment in `changelog.d/` describes the change.

## Acceptance criteria

- An issue that asks to say "release v1.5.0 consumed the fragment" in a specification → no test file changes, `no-tests.md` gives the reason, and the run reaches review.
- A change to a command's error message and to its guide → a test checks the message the command prints; none searches the guide.
- A diff with a test that searches `functional.md` for a sentence → the standards review has a `test` finding on that test asking to remove it.
- A diff with a test that a script parses a fragment's `Step:` line → no such finding.
- A change whose test cases include one marked as checked by review and one not, with a test referencing only the second → the red gate does not name the first.

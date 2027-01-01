# Test cases: digit-first subjects in the gates (#298)

Requirement FR-ISSUEID-298 of the issue is FR-ISSUEID-298-01 in the specification. Automated cases go in `tests/gates.test.sh` (real git repository, real gate functions, as the existing gate tests do).

Fixture `digit`: a subject `2FA` whose `functional.md` holds `FR-2FA-001` on the base branch. The change adds `FR-2FA-273-01` (list item `- **FR-2FA-273-01**: text`), with a use case file, a `technical.md` and a `testcases.md`.

### TC-001 Spec gate counts digit-first requirements
Covers: FR-ISSUEID-298-01, UC-ISSUEID-298-01. Level: integration.
- Given fixture `digit` where the change adds `FR-2FA-273-01`, and a second change that edits the text of `FR-2FA-001` only
- When the spec gate runs on each
- Then both pass (exit 0, no output), and the listed requirements are `FR-2FA-273-01` (first) and `FR-2FA-001` (second).
- Corner: a line only citing `FR-2FA-273-01` in prose defines none, so the gate fails with the "define no requirement" message.

### TC-002 Use case gate accepts a digit-first citation
Covers: FR-ISSUEID-298-01, UC-ISSUEID-298-01. Level: integration.
- Given use case files citing only `FR-2FA-273-01`, only `FR-2FA-001`, and both
- When the use case gate runs on each
- Then all three pass.
- Corner: a file citing only `UC-2FA-273-01` fails with `<file> does not reference any FR ID`.

### TC-003 Test case gate names a digit-first requirement with no case
Covers: FR-ISSUEID-298-01, UC-ISSUEID-298-01. Level: integration.
- Given the change defines `FR-2FA-273-01` and modifies `FR-2FA-001`; `testcases.md` cites both
- When the test case gate runs
- Then it passes.
- Given instead `testcases.md` cites `FR-2FA-001` only
- Then it fails and prints exactly `requirement FR-2FA-273-01 has no test case`, and no line for `FR-2FA-001`.
- Corner: citing only `FR-2FA-273-010` does not count for `FR-2FA-273-01`.

### TC-004 Implement gate fails when a digit-first requirement is deleted or emptied
Covers: FR-ISSUEID-298-01, UC-ISSUEID-298-01. Level: integration.
- Given fixture `digit` with both `FR-2FA-001` and `FR-2FA-273-01` committed in `functional.md`
- When the implement gate runs after the line of `FR-2FA-001` is deleted
- Then it fails with `requirement FR-2FA-001 was deleted from <file>`; the same for `FR-2FA-273-01`.
- When instead the line is kept with its text removed, it fails with `requirement FR-2FA-001 was emptied in <file>` (same for `FR-2FA-273-01`).
- When both lines are intact, or only another line changes, the gate passes.
- Corner: deleting `FR-2FA-273-01` while `FR-2FA-001` remains still fails, naming only `FR-2FA-273-01`.

### TC-005 Digit-first and capital-first subjects behave alike
Covers: FR-ISSUEID-298-01, UC-ISSUEID-298-01. Level: integration (end of the gate chain).
- Given the same change built once with subject `2FA` and once with subject `TFA`, both mixing sequential and issue-numbered requirements
- When the spec, use case, test case and implement gates run in order on each
- Then the two runs give identical exit codes and identical messages apart from the subject name.

### TC-006 Technical specification documents the same subject grammar
Covers: FR-ISSUEID-298-01. Level: review (documentation, never pinned by a test).
- Given `docs/specifications/issue-identifiers/technical.md`
- Then its description of the identifier pattern allows a digit as first character of the subject, as `core/bin/gates.sh` does.

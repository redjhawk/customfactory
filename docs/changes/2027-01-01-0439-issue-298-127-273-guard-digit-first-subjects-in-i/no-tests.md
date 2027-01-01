# No failing tests for #298

The behaviour this change guards already holds on the base branch: `core/bin/gates.sh` lines 13 and 27 read a subject that starts with a digit (`[A-Z0-9]`), and the technical specification says it is not changed. The change's only edit outside the tests is the specification itself, already made by the earlier stages:

- `docs/specifications/issue-identifiers/technical.md`: the `ID_TOKEN` line now reads `(FR|UC|TS)-[A-Z0-9][A-Z0-9-]*[A-Z0-9]` and says a subject may start with a digit (commit 3f12f0e, with the section "Digit-first subjects (issue #298)").
- `docs/specifications/issue-identifiers/functional.md`: the subject grammar and FR-ISSUEID-298-01 (commit 5faca70).

So no test can fail before an implementation: there is none to write. The tests of TC-001 to TC-005 are in `tests/gates.test.sh` (section "subjects that start with a digit (#298)") as regression checks and pass; they fail if a later change narrows the first character of a subject to a capital. TC-006 is checked by review.

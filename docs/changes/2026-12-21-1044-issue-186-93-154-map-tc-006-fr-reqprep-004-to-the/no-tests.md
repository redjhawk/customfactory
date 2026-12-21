# No failing tests for #186

The whole change is an edit of `docs/specifications/request-preparation/technical.md`, which the technical specification stage already made in commit d230f20 (`docs(tech): technical specification for #186`):

- the test-case table row `TC-004, TC-006, TC-009, TC-019` became `TC-004, TC-009, TC-019` (still `evals/scenarios/skill-request-writes-issues/`), and a new row `TC-006` names `evals/scenarios/skill-request-interview/`, `tests/interview.test.sh` and `tests/static.test.sh`;
- the Risks line on two questions in one message names `skill-request-interview` as the guard and says `skill-request-writes-issues` does not guard the rule.

The code stages cannot edit `docs/specifications/`, so nothing is left to implement. The cases TC-001 to TC-006 of `testcases.md` are in `tests/static.test.sh` (names starting with `#186`) as regression checks. They pass on this branch, and they fail on the file before d230f20: there, TC-006 shares the `skill-request-writes-issues` row (TC-001, TC-002, TC-003 fail) and the Risks line names no interview scenario (TC-004 fails).

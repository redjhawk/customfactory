# Technical note for #186

Subject: request-preparation (`docs/specifications/request-preparation/technical.md`, edited in this stage: `docs/specifications/` is outside the paths the code stages may edit).

- Tiers: documentation only. Skill, scripts, supervisor, prompts, evals, API contract, schema: not affected.
- Change: the "Test files per test case" row of TC-006 now names `evals/scenarios/skill-request-interview/`, `tests/interview.test.sh` and `tests/static.test.sh`; TC-006 left the `skill-request-writes-issues` row. The Risks line names `skill-request-interview` as the guard.
- TS mapping: TS-REQPREP-001 (FR-REQPREP-004) keeps its text; FR-REQPREP-018 is met by the table row and the Risks line above.
- Tests: TC-001 to TC-006 of `testcases.md` in `tests/static.test.sh` (text checks of the technical.md table and Risks, file existence).
- Files to change by the code stages: `tests/static.test.sh` only.
- Risk: none; no migration, no refactoring.

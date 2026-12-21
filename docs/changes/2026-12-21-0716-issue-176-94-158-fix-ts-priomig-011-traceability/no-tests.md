# No red tests for #176

The whole change is an edit of the specification documents under `docs/specifications/`, which the code stages cannot edit. The techspec stage already made it in commit `ce81175` ("docs(tech): technical specification for #176"):

- `docs/specifications/priority-migration/technical.md`: TS-PRIOMIG-011 now traces to `FR-PRIOMIG-021, FR-PRIOMIG-009` (was `FR-PRIOMIG-019, FR-PRIOMIG-009`).
- `docs/specifications/priority-migration/functional.md`: FR-PRIOMIG-021 states it is #158's requirement, plus a "Traceability (#176)" note.

`git diff main` shows these edits hold everything the issue asks for, so no test can fail before an implementation: there is nothing left to implement.

`tests/priority-migration-traceability.test.sh` (TC-001, TC-002, TC-003) stays as a regression check of the trace and runs from `tests/run.sh`; it passes (7 passed, 0 failed).

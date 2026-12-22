# Test cases for #186

Change: documentation only. `docs/specifications/request-preparation/technical.md` (test-case table row for TC-006, Risks line) is re-pointed to the interview scenario. All cases are offline text checks in `tests/static.test.sh` (a doc check reading the file, no model process). They name the file's own TC numbers of the request-preparation table as "table TC-006" to avoid confusion with the TC-NNN below.

| ID | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-001 | FR-REQPREP-018, UC-REQPREP-013 | integration (doc check on the real file) | Given `docs/specifications/request-preparation/technical.md`. When the table row listing table TC-006 is located (the row whose first cell contains `TC-006` and the row of the interview scenario). Then that row contains the literal paths `evals/scenarios/skill-request-interview/`, `tests/interview.test.sh` and `tests/static.test.sh`. | The three paths are in the same row as `TC-006`, not merely somewhere in the file. |
| TC-002 | FR-REQPREP-018, UC-REQPREP-013 | integration (doc check) | Given the same file. When every table row whose first cell lists `TC-006` is read. Then none of them contains `skill-request-writes-issues`. | TC-006 listed in a combined cell with other IDs (e.g. `TC-004, TC-006, …`) still fails the check: it must sit in a row of its own, or one without that scenario. |
| TC-003 | FR-REQPREP-018, UC-REQPREP-013 | integration (doc check) | Given the same file. When the rows of TC-004, TC-009 and TC-019 are read. Then they still name `evals/scenarios/skill-request-writes-issues/` (with `tests/static.test.sh` for TC-019's checker part), and none of them lists `TC-006`. | Rows unchanged apart from dropping TC-006 from the shared cell. |
| TC-004 | FR-REQPREP-018, UC-REQPREP-013 | integration (doc check) | Given the same file. When the Risks section is read, the line about a model asking two questions in one message. Then it contains `skill-request-interview` and does not contain `skill-request-writes-issues`. | The line is found by its subject (two questions in one message), not by line number; the old wording "the skill text and the eval (TC-006) are the only guard" no longer names a scenario other than the interview. |
| TC-005 | FR-REQPREP-018, UC-REQPREP-013 | integration (doc check) | Given the paths named by the TC-006 row. When each is checked on disk. Then `evals/scenarios/skill-request-interview/scenario.sh`, `tests/interview.test.sh` and `tests/static.test.sh` exist. | No dangling reference. |
| TC-006 | FR-REQPREP-018, UC-REQPREP-013 | integration | When `tests/run.sh` runs. Then `tests/static.test.sh` passes with the new checks and starts no model process. | Offline guarantee; a pre-change copy of the file (TC-006 mapped to `skill-request-writes-issues`) makes TC-001/TC-002 fail. |

## Coverage

- FR-REQPREP-018: TC-001 to TC-006.
- UC-REQPREP-013: TC-001 to TC-006 (main flow steps 2 and 3: TC-001, TC-004; alternative 2a: TC-002; alternative 2b: TC-003).

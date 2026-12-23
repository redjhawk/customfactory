# Test cases: issue #192

Change: the functional specification of request-preparation records the closing-confirmation rule (FR-REQPREP-004) and lists the one paragraph #154 added to the skill. No skill text, evaluation or test changes behaviour. The cases are offline text checks on the two documents, plus the existing turn checks that already prove the rule on transcripts.

Requirement covered: FR-REQPREP-004. Use cases: UC-REQPREP-014 (closing confirmation), UC-REQPREP-002 (one question at a time).

| ID | Covers | Level | Given / When / Then | Corner cases |
|----|--------|-------|---------------------|--------------|
| TC-001 | FR-REQPREP-004, UC-REQPREP-014 | unit (offline text check, `tests/static.test.sh`) | Given `docs/specifications/request-preparation/functional.md`. When its FR-REQPREP-004 line is read. Then it contains "closing confirmation" and states that a message that asks nothing carries no ➡️. | The rule sits on the requirement line, not only in Behaviour; a reworded line that drops either half fails. |
| TC-002 | FR-REQPREP-004, UC-REQPREP-014 | unit (offline text check) | Given the same specification. When its "One question per message" section is read. Then it has the literal `❓ **Shared understanding**:` and says a ➡️ never comes without its ❓. | Section located by heading; text elsewhere does not satisfy it. |
| TC-003 | FR-REQPREP-004 | unit (offline text check) | Given the same specification. When its Exclusions section is read. Then no line contains "changes no text of the skill", and one line says #154 adds one paragraph to the skill (the closing-confirmation rule) and that `skill-request-writes-issues` and the offline TC-006 check stay unchanged. | The stale wording must be absent in the whole file, not only on the old line. |
| TC-004 | FR-REQPREP-004, UC-REQPREP-014 | unit (offline text check) | Given `skills/factory-request/SKILL.md`. When it is read. Then exactly one paragraph states the closing-confirmation rule: `❓ **Shared understanding**` with a ➡️ and "a ➡️ never comes without its ❓"; the skill still has exactly one message block (existing check at `tests/static.test.sh:399`). | Guards the paragraph against being reverted as scope creep; a second message block fails the existing check. |
| TC-005 | FR-REQPREP-004, UC-REQPREP-014 | integration (existing `tests/interview.test.sh`, TC-008 there, fixture `recommendation-in-closing.md`) | Given a recorded transcript whose closing turn 5 holds a ➡️ and no ❓. When the turn checks run. Then the result fails naming turn 5 and "recommendation without question". | Same defect in the middle of a session is also reported with its turn. No new test code. |
| TC-006 | FR-REQPREP-004, UC-REQPREP-014 | integration (existing `tests/interview.test.sh`, TC-001 there, fixture `conforming.md`) | Given a conforming transcript whose closing turn is a ❓ Shared understanding with its ➡️, after question turns. When the turn checks run. Then it passes. | Closing confirmation counted as a question turn. |
| TC-007 | FR-REQPREP-004, UC-REQPREP-002 | integration (existing `tests/interview.test.sh`, TC-003, TC-009 there) | Given transcripts with two ❓ in one message, and with one ❓ and two ➡️. When the turn checks run. Then each fails naming its turn and reason ("more than one question", "more than one recommendation"). | Exactly-one rule per message holds alongside the closing rule. |
| TC-008 | FR-REQPREP-004 | end-to-end (existing, model-driven `evals/scenarios/skill-request-interview/`, run by `evals/run.sh`, not offline) | Given a need with three open decisions. When the interview runs to its end. Then every question turn has one ❓ and one ➡️, and the closing turn has no ➡️ without ❓. | Not run offline; listed so the user flow has an end-to-end proof. |

## Coverage

- FR-REQPREP-004: TC-001 to TC-008.
- UC-REQPREP-014: TC-001, TC-002, TC-004, TC-005, TC-006.
- UC-REQPREP-002: TC-007.

## Notes for the tests stage

- TC-001 to TC-004 are new offline checks (add to `tests/static.test.sh`, which already reads the skill and the specification files). TC-005 to TC-008 already exist; the tests stage adds nothing for them and must keep them green.
- Expected values are literals (the quoted phrases above), not recomputed from the documents.

# No failing tests: the change is already made

Issue #192 changes only `docs/specifications/request-preparation/functional.md`, and the functional specification stage already made every edit the issue asks for, in commit 5faf9ac ("docs(spec): functional specification for #192"):

- the Exclusions line on #154 now says it adds one paragraph to the skill (the closing-confirmation rule) and leaves `skill-request-writes-issues` and the offline TC-006 check unchanged; "changes no text of the skill" is gone;
- "One question per message" states the closing confirmation (`❓ **Shared understanding**: …` with its ➡️) and that a ➡️ never comes without its ❓;
- FR-REQPREP-004 states the same rule.

The skill paragraph (`skills/factory-request/SKILL.md:27`) already exists from #154. No skill text, evaluation or script changes.

The four text checks of the test cases (#192 TC-001 to TC-004) are in `tests/static.test.sh` as regression checks. They pass on this branch and TC-001 to TC-003 fail against the specification on `main`. TC-005 to TC-008 are the existing checks of `tests/interview.test.sh` (TC-008, TC-001, TC-003, TC-009 there) and the model-driven `skill-request-interview` scenario. All of them pass.

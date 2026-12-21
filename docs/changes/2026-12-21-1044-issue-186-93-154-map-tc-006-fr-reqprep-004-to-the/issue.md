# Issue #186 [#93 › #154] Map TC-006 (FR-REQPREP-004) to the interview evaluation in request-preparation technical.m

**Problem**: `docs/specifications/request-preparation/technical.md:107` maps TC-006 (one question per message) to `evals/scenarios/skill-request-writes-issues/`. That scenario is a single `claude -p` call and never sees an interview message. The Risks line at :131 says the same.

**Suggested work**: in the row at :107, move TC-006 to `evals/scenarios/skill-request-interview/`, with the turn checks in `tests/interview.test.sh` and the offline text check kept in `tests/static.test.sh`. Reword the Risks line at :131 so it names the interview scenario as the guard.

**If left as is:** The test-case table of request-preparation keeps saying that the one-question-per-message rule (FR-REQPREP-004) is covered by `skill-request-writes-issues`. Someone who changes or trims that scenario, or audits coverage, will look in the wrong place and may think the rule is guarded twice or not at all.

Part of #154. From review finding R1-01 on #185 (`docs/changes/2026-12-20-2141-issue-154-89-93-evaluate-the-one-question-per-mes/followups.md`).

## Comments by trusted authors


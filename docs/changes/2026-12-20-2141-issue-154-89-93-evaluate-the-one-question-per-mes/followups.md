# Follow-ups of #154

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Map TC-006 (FR-REQPREP-004) to the interview evaluation in request-preparation technical.m

Issue: https://github.com/redjhawk/customfactory/issues/186

**Problem**: `docs/specifications/request-preparation/technical.md:107` maps TC-006 (one question per message) to `evals/scenarios/skill-request-writes-issues/`. That scenario is a single `claude -p` call and never sees an interview message. The Risks line at :131 says the same.

**Suggested work**: in the row at :107, move TC-006 to `evals/scenarios/skill-request-interview/`, with the turn checks in `tests/interview.test.sh` and the offline text check kept in `tests/static.test.sh`. Reword the Risks line at :131 so it names the interview scenario as the guard.

**If left as is:** The test-case table of request-preparation keeps saying that the one-question-per-message rule (FR-REQPREP-004) is covered by `skill-request-writes-issues`. Someone who changes or trims that scenario, or audits coverage, will look in the wrong place and may think the rule is guarded twice or not at all.

## R1-03 `evals/interview.sh:65-68` repeats the model, effort and max-turns defaults and the env sc

`evals/interview.sh:65-68` repeats the model, effort and max-turns defaults and the env scrub of `evals/lib.sh` (lines 52-56 and `skill_agent` at :127-131). Either keep the defaults in one shared place, or add a header comment saying why the player cannot reuse `skill_agent` (it needs `--resume` and stream-json, and must run without lib.sh).

## R1-04 `evals/interview.sh:42`: name the bar of three question turns (for example `INTERVIEW_MIN_

`evals/interview.sh:42`: name the bar of three question turns (for example `INTERVIEW_MIN_QUESTIONS=3`) next to `INTERVIEW_MAX_ANSWERS` at :8. At :39, rewrite the double negation `[ "$q" -gt 1 ] || [ "$r" -le 1 ] || ...` as an `if [ "$q" -eq 1 ] && [ "$r" -gt 1 ]`.

## R4-01 Record the closing-confirmation rule of /factory-request in the request-preparation functi

Issue: https://github.com/redjhawk/customfactory/issues/192

**Problem**: `docs/specifications/request-preparation/functional.md:37` says "Issue #154 changes no text of the skill". But #154 added a paragraph to `skills/factory-request/SKILL.md:27`, at the owner's request after the first CI run of the interview evaluation. The paragraph says the closing confirmation is a ❓ question with its ➡️, and that a ➡️ never comes without its ❓. `technical.md:142` already records it.

**Suggested work**: reword the exclusion on line 37. It should say that #154 adds that one paragraph to the skill, and that it changes neither `skill-request-writes-issues` nor the offline TC-006 check. Add the rule under "One question per message" or "Evaluating the interview (issue #154)": every message that asks the owner something, the closing confirmation of the shared understanding included, is one ❓ with its ➡️, and a message that asks nothing carries no ➡️. You can also extend FR-REQPREP-004 to say so.

**If left as is:** The functional spec says #154 changes no skill text. A later stage or reviewer that trusts it may treat the closing-confirmation paragraph of SKILL.md as scope creep and revert it. The interview evaluation would then fail again on a closing turn that has a ➡️ and no ❓.

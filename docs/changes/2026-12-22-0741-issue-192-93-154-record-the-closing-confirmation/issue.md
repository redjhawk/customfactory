# Issue #192 [#93 › #154] Record the closing-confirmation rule of /factory-request in the request-preparation functi

**Problem**: `docs/specifications/request-preparation/functional.md:37` says "Issue #154 changes no text of the skill". But #154 added a paragraph to `skills/factory-request/SKILL.md:27`, at the owner's request after the first CI run of the interview evaluation. The paragraph says the closing confirmation is a ❓ question with its ➡️, and that a ➡️ never comes without its ❓. `technical.md:142` already records it.

**Suggested work**: reword the exclusion on line 37. It should say that #154 adds that one paragraph to the skill, and that it changes neither `skill-request-writes-issues` nor the offline TC-006 check. Add the rule under "One question per message" or "Evaluating the interview (issue #154)": every message that asks the owner something, the closing confirmation of the shared understanding included, is one ❓ with its ➡️, and a message that asks nothing carries no ➡️. You can also extend FR-REQPREP-004 to say so.

**If left as is:** The functional spec says #154 changes no skill text. A later stage or reviewer that trusts it may treat the closing-confirmation paragraph of SKILL.md as scope creep and revert it. The interview evaluation would then fail again on a closing turn that has a ➡️ and no ❓.

Part of #154. From review finding R4-01 on #185 (`docs/changes/2026-12-20-2141-issue-154-89-93-evaluate-the-one-question-per-mes/followups.md`).

## Comments by trusted authors


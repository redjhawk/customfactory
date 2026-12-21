# Issue #154 [#89 › #93] Evaluate the one-question-per-message interview of /factory-request

**Problem**: TC-006 (FR-REQPREP-004) is mapped to `evals/scenarios/skill-request-writes-issues/` in `docs/specifications/request-preparation/technical.md:106`. The scenario runs unattended through `skill_agent` (`evals/lib.sh:127`), a single `claude -p` call, so it never sees an interview message. The only coverage is the static text check at `tests/static.test.sh:401`.

**Suggested work**: add multi-turn support to `evals/lib.sh` (for example `--resume` with scripted owner answers, keeping each assistant message). Then add a scenario with a need that has three open decisions. It asserts that each message holds exactly one ❓ question with one ➡️ recommendation, that the next question comes only after the answer, and that one of the questions is the priority question. If that cannot be done, record in the test case catalogue that TC-006 is covered only by the static check.

**If left as is:** A change to the skill or the model that makes /factory-request ask several questions in one message again (FR-REQPREP-004) passes every test and evaluation, because nothing observes the interview messages.

Part of #93. From review finding R1-01 on #153 (`docs/changes/2026-12-13-2011-issue-93-89-ask-for-the-priority-the-documentati/followups.md`).

## Comments by trusted authors

### redjhawk at 2026-12-21T06:58:49Z

PR #185 conflicted with `main` only in CHANGELOG.md: #156 was released as 1.2.8 while this change also used 1.2.8. I merged `main` into `ai-dev/issue-154` and moved this change to 1.2.9 (`core/VERSION` and its own CHANGELOG entry above 1.2.8); `tests/static.test.sh`, `tests/interview.test.sh` and `tests/priority-migration-docs.test.sh` pass. Resume the merge once the checks pass.

### redjhawk at 2026-12-21T19:37:13Z

The evals check of PR #185 failed on this change: the new `skill-request-interview` scenario passed 2 of 3 runs, and run 3 ended the interview (turn 10) with a ➡️ recommendation and no ❓ question. The factory could not read that log, so I set the change back to `implement` on the branch (commit d5b0e2d), with the failure and the closing turn in `blocking.md`. Fix the skill's closing confirmation; do not weaken the check.

### redjhawk at 2026-12-21T20:50:42Z

I resolved the conflict with `main` on `ai-dev/issue-154` (883c0d3; `chore(factory): merge main into #154 (tests relocked)`): this change is now 1.2.11, the priority-migration tests take main's content (my earlier hand merge lacked the relock subject, so they had been restored to the TDD red commit), `tests/run.sh` is main's list plus `tests/interview.test.sh`, and `tests.lock` is recomputed. Continue with the implementation: `blocking.md` holds the evals failure to fix.


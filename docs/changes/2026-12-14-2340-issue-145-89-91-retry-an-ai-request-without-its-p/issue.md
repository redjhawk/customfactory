# Issue #145 [#89 › #91] Retry an AI request without its priority label only when the label is missing

**Problem:** `core/bin/lib.sh:528-529` retries `gh issue create` without `--label priority:$priority` whenever the first call fails, for any reason.

**Suggested work:** after `ensure_priority_label`, check that `priority:$priority` exists (`gh label list --search` or `gh api repos/{owner}/{repo}/labels/priority:$priority`) and call `gh issue create` once with the labels that exist. Add a test where the first create fails with the label present and expect no second create.

**If left as is:** A timeout or 5xx after GitHub created the issue makes the factory open a second AI request with no priority label; its work is then gated as `no priority` and the summary says `set by the owner` although the owner did nothing.

Part of #91. From review finding R1-03 on #142 (`docs/changes/2026-12-13-1309-issue-91-89-open-the-factory-s-own-work-as-ai-re/followups.md`).

## Comments by trusted authors

### redjhawk at 2026-12-16T20:29:00Z

The evals check of PR #164 did not fail on this change. Its log was not empty; the factory (then 0.11.2) could not read it. The full log shows 36 of 37 scenarios passed: only `review-standards-finds-smells` was below its bar, in one run, and it covers `prompt:review-standards`, which this change does not touch. It is the agent's variance, not a defect to fix.

Resume without changing the code for that check: bring the branch up to date with `main` (PR #164 conflicts with it now, after the update to factory 1.2.5 in #170) and let the checks run again.

### redjhawk at 2026-12-19T08:58:45Z

The evals check of PR #164 failed on the Claude account's 5-hour usage limit, not on this change (`INFRA: ... stopped by the Claude usage limit`, then the scenarios cut short counted as below their bar). It has been re-run and passes now (run 49924913954). All checks are green: resume the merge.


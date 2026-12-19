# Issue #158 [#89 › #94] Priority migration: recognise an earlier AI request without relying on later edits

**Problem:** `core/bin/priority-migration.sh:137-142,163-171`. Idempotency depends on the 'Work: #<n>' body edit or the sub-issue link succeeding after creation.

**Suggested work:** make `holder()` also match an open `type:ai-request` whose body contains the migration's 'for #<n>' text, which `open_ai_request` always writes. Or include 'Work: #<n>' in the body at creation.

**If left as is:** When both the body edit and the sub-issue link of a new AI request fail, the next run of the update (e.g. the workflow refreshing its PR the next day) opens a second AI request for the same work, which breaks FR-PRIOMIG-009.

Part of #94. From review finding R1-03 on #155 (`docs/changes/2026-12-14-0929-issue-94-89-migrate-a-project-to-request-priorit/followups.md`).

## Comments by trusted authors

### redjhawk at 2026-12-19T08:53:57Z

The evals check of PR #167 did not fail on this change. Its log (run 49451910095) was not empty; the factory, then 0.11.2, could not read it. The job hit the Claude account's 5-hour usage limit (`INFRA: ... stopped by the Claude usage limit`), and the scenarios it cut short counted as below their bar. The empty `blocking.md` has no finding to fix.

Resume without changing the code for that check: bring the branch up to date with `main` (PR #167 conflicts with it now, after the factory updates up to 1.2.5) and let the checks run again.


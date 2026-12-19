# Issue #158 [#89 › #94] Priority migration: recognise an earlier AI request without relying on later edits

**Problem:** `core/bin/priority-migration.sh:137-142,163-171`. Idempotency depends on the 'Work: #<n>' body edit or the sub-issue link succeeding after creation.

**Suggested work:** make `holder()` also match an open `type:ai-request` whose body contains the migration's 'for #<n>' text, which `open_ai_request` always writes. Or include 'Work: #<n>' in the body at creation.

**If left as is:** When both the body edit and the sub-issue link of a new AI request fail, the next run of the update (e.g. the workflow refreshing its PR the next day) opens a second AI request for the same work, which breaks FR-PRIOMIG-009.

Part of #94. From review finding R1-03 on #155 (`docs/changes/2026-12-14-0929-issue-94-89-migrate-a-project-to-request-priorit/followups.md`).

## Comments by trusted authors

### redjhawk at 2026-12-19T08:53:57Z

The evals check of PR #167 did not fail on this change. Its log (run 49451910095) was not empty; the factory, then 0.11.2, could not read it. The job hit the Claude account's 5-hour usage limit (`INFRA: ... stopped by the Claude usage limit`), and the scenarios it cut short counted as below their bar. The empty `blocking.md` has no finding to fix.

Resume without changing the code for that check: bring the branch up to date with `main` (PR #167 conflicts with it now, after the factory updates up to 1.2.5) and let the checks run again.

### redjhawk at 2026-12-19T09:03:25Z

I resolved the merge conflict with `main` on `ai-dev/issue-158` (commit 603d6b7, `chore(factory): merge main into #158 (tests relocked)`). Both sides had appended to the same places, so both are kept. #157 had already taken FR-PRIOMIG-019, UC-PRIOMIG-010, TS-PRIOMIG-009 and release 1.2.5, so this change now uses FR-PRIOMIG-021, UC-PRIOMIG-011, TS-PRIOMIG-011 and release 1.2.7 (`core/VERSION` and `CHANGELOG.md`). `tests.lock` is recomputed. `tests/priority-migration.test.sh`, `tests/priority-migration-docs.test.sh` and `tests/static.test.sh` pass.

The empty `blocking.md` is not a finding: the earlier evals failure was the Claude account's usage limit. Continue: let the checks run again and merge.


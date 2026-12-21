# Issue #184 [#94 › #156] Align the label-definitions exclusion of the priority migration spec with ai-dev removal f

**Problem:** `docs/specifications/priority-migration/functional.md:34` says `ai-dev`, `priority:high` and `priority:low` are 'not deleted from the repository; only removed from issues'. Since #156, `ai-dev` is also removed from pull requests (Scope line 25, line 37, line 62, FR-PRIOMIG-007).

**Suggested work:** reword line 34 to say that the label definitions are not deleted from the repository, and that the labels are removed only from issues (and, for `ai-dev`, from pull requests). Do not change the code or tests.

**If left as is:** The functional spec keeps contradicting itself: a later change or review checked against the exclusion on line 34 may flag or revert the removal of ai-dev from pull requests, which is the mismatch #156 set out to remove.

Part of #156. From review finding R1-01 on #183 (`docs/changes/2026-12-20-2141-issue-156-89-94-settle-whether-the-priority-migra/followups.md`).

## Comments by trusted authors


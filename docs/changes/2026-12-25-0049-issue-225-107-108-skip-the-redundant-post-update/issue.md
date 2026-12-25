# Issue #225 [#107 › #108] Skip the redundant post-update review round after a suite failure

**Problem**: `suite_failed_after_update` (`core/bin/factory.sh:1459`) leaves `update_review_pending=1`, so after the implement → review → triage loop, `stage_merge` (`core/bin/factory.sh:1527`) runs `review_after_update` again, a second review round on the merge resolution that the implement round's review already covered (it reviews the changes since `reviewed_head`, merge commit included). That round counts towards `FACTORY_MAX_ROUNDS`.

**Suggested work**: clear `update_review_pending` when the suite failure sends the change back to implement (or when any review round starts), update `docs/specifications/merge-update/technical.md` step 2, and add a test: a suite failure after an agent-resolved update, then green, gives one review round only.

**If left as is:** After a conflicted update whose suite fails, the change gets a second, redundant review round on code the implement round's review already covered; it counts against FACTORY_MAX_ROUNDS and can stop the run as needs-input/max-rounds for no reason.

Part of #108. From review finding R1-01 on #224 (`docs/changes/2026-12-24-2042-issue-108-107-update-a-ready-pull-request-from-th/followups.md`).

## Comments by trusted authors


# Follow-ups of #108

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Skip the redundant post-update review round after a suite failure

Issue: https://github.com/redjhawk/customfactory/issues/225

**Problem**: `suite_failed_after_update` (`core/bin/factory.sh:1459`) leaves `update_review_pending=1`, so after the implement → review → triage loop, `stage_merge` (`core/bin/factory.sh:1527`) runs `review_after_update` again, a second review round on the merge resolution that the implement round's review already covered (it reviews the changes since `reviewed_head`, merge commit included). That round counts towards `FACTORY_MAX_ROUNDS`.

**Suggested work**: clear `update_review_pending` when the suite failure sends the change back to implement (or when any review round starts), update `docs/specifications/merge-update/technical.md` step 2, and add a test: a suite failure after an agent-resolved update, then green, gives one review round only.

**If left as is:** After a conflicted update whose suite fails, the change gets a second, redundant review round on code the implement round's review already covered; it counts against FACTORY_MAX_ROUNDS and can stop the run as needs-input/max-rounds for no reason.

## R1-02 `review_after_update` (`core/bin/factory.sh:1474`) names the resolved files from the globa

`review_after_update` (`core/bin/factory.sh:1474`) names the resolved files from the global `AGENT_FILES`, empty in a run resumed after a crash following the update push. Save the agent-resolved files in `state.json` next to `update_review_pending` (or read them from the `## <file>` headings of `merge-resolution.md`) and use them in the max-rounds stop text.

## R1-03 Define the merge record name once (for example `MERGE_RECORD_FILE` in `core/bin/lib.sh`) a

Define the merge record name once (for example `MERGE_RECORD_FILE` in `core/bin/lib.sh`) and use it in `tools_for` (`core/bin/lib.sh:642`), the run context line (`core/bin/factory.sh:575`) and `update_branch` / `restore_merge_record` / `post_resolution_comment` in `core/bin/factory.sh`.

## R1-04 In `post_resolution_comment` (`core/bin/factory.sh:1449`), rename the inner loop variable

In `post_resolution_comment` (`core/bin/factory.sh:1449`), rename the inner loop variable to `kept` and declare it `local`.

## R1-05 Move the post-update checks of `stage_merge` (`core/bin/factory.sh:1517-1531`: suite, revi

Move the post-update checks of `stage_merge` (`core/bin/factory.sh:1517-1531`: suite, review round, `wait_pr_head`) into one helper such as `after_update_checks`, and declare `updated` and `suite` with the other locals at the top of the function.

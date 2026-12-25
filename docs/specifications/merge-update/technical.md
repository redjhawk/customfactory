# Update of a ready pull request at the merge stage: technical specification

Functional specification: [functional.md](functional.md). Issue #108 (part of #107). Test cases: `docs/changes/2026-12-24-2042-issue-108-107-update-a-ready-pull-request-from-th/testcases.md`. It builds on [base-merge](../base-merge/technical.md) (`resolve_conflicts no-tests`, `keep_both_locked`, `relock_tests`), already on the base branch.

## Tiers

- **Bash scripts (`core/bin`)**: affected. `factory.sh` (`stage_merge`, `update_branch` and helpers, `resolve_conflicts`, `stop_for_user` text for `merge-failed`), `lib.sh` (the `merge` tool profile), `progress.sh` (a cause name).
- **Prompts**: affected. `core/prompts/merge.md` (the record of the resolution).
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected. `merge-conflict` is not in `RETRIED` or `REPAIRED`, so `decide` already answers `none` (needs the owner). FR-MERGEUPDATE-017 is only proved by a test.
- **Skills, templates, install.sh, evals**: not affected.
- **Persistence**: three new keys in `state.json`, each optional (see Design). Old states read as 0/unset; no migration, nothing to roll back. The merge commit made by the update is an ordinary commit on the change branch.
- **API contract / cross-component contract**: none (one component, no HTTP or message interface).
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/FUNCTIONAL_SPECIFICATIONS.md` (link), `changelog.d/108.md`.

## Design

### State

- `conflict_resolutions` (integer, default 0): conflict resolutions made at the merge stage. Incremented by 1 only after a conflicted update was resolved and committed. Written in the same `checkpoint` as the merge commit, so a stop or crash after it keeps the value (FR-011, FR-012).
- `update_suite_pending` (`1` or unset/`0`): the last update was pushed and its suite run has not passed yet.
- `update_review_pending` (`1` or unset/`0`): the last update had agent-resolved files and no review round has covered it yet. Cleared when the review round starts at the merge stage (step 3) and when a suite failure sends the change back to `implement` (step 2), because the review after `implement` then covers the update. A later update with agent-resolved files sets it again (FR-019).

The two pending keys make the later steps run again after a crash or a stop between the push and the step, so a branch update is never merged unchecked (FR-006, FR-008, FR-009).

### `stage_merge` (factory.sh)

Order, after the existing security scan, the `--no-push` exit and `checkpoint "ready to merge"`:

1. `update_branch` (below). It reports through `BRANCH_UPDATED` (`1` when it made an update), not its exit status, so that `set -e` still applies inside it. When it made an update, `stage_merge` returns: the main loop runs `stage_merge` again on the new head (the stage is still `merge`; the scan runs again on the updated code), so every later step sees the updated branch. When the branch is not behind it does nothing (FR-003).
2. `update_suite_pending = 1`: run `run_all_tests`, output through `gate_log`. Failure: write `$CHANGE_DIR/blocking.md` (`# Suite failure after updating from <base>`, a fenced block with `tail -60` of the output), clear `update_suite_pending` and `update_review_pending` (both in `suite_failed_after_update`; the review round that follows `implement` covers the changes since `reviewed_head`, merge commit included, so the first review round after the update satisfies the requirement, whatever sent the change to it; FR-019), `goto_stage implement "chore(factory): the suite fails after updating from <base>, back to implementation" merge-update` and return (FR-006). Success: set `update_suite_pending 0`, checkpoint.
3. `update_review_pending = 1`: `series = round - series_start` (state `round`, `series_start`, as in `stage_triage`). When `series >= MAX_ROUNDS`: `state_set series_start "$round"`, `state_set update_review_pending 0`, `stop_back review max-rounds`, then `stop_for_user needs-input max-rounds` with a text that says the resolved conflict in `<files>` needs a review round and all rounds of the series are used; the update is already pushed (step 1's checkpoint); the pull request is not merged (FR-010). The next run starts at `review` with a new series. Otherwise: `state_set update_review_pending 0`, `goto_stage review "chore(factory): review of the update from <base> (#$ISSUE)" merge-update` and return. The review stage numbers the round as always (`round + 1`), and a triage without blocking findings `advance`s to `merge` (FR-009, flow 5).
4. Everything as today: `checks_gate`, sensitive files, one-way changes, `gh pr merge`. The checks are read after a wait until the pull request's head is the pushed commit (`wait_pr_head`, below) (FR-007, FR-008).
5. `gh pr merge` failure: `git fetch -q origin <base>`; when `origin/<base>` is not an ancestor of `HEAD`, run `update_branch` and return (the loop continues at step 1) (FR-002). Otherwise the `merge-failed` stop as today, with the text "Fix the cause (branch protection, a required review or check) and run the factory again, or merge it by hand." The old text suggested updating the branch, which the factory now does (FR-016).

The loop is bounded: a conflicting update raises `conflict_resolutions` and the third stops; a conflict-free update only happens when the base moved again.

### `update_branch` (factory.sh)

1. `git fetch -q origin "$FACTORY_BASE_BRANCH"`. When `origin/<base>` is an ancestor of `HEAD`: `BRANCH_UPDATED=0` (nothing done). Each "return 0" below sets `BRANCH_UPDATED=1`.
2. `git merge --no-ff --no-commit "origin/<base>"`.
   - **No conflict** (exit 0): `commit_base_merge` (below); `update_suite_pending=1`; no count change; `checkpoint`; return 0.
   - **Failed**: `files = git diff --name-only --diff-filter=U | sort`. When `files` is empty (a failure that is not a conflict) or after any stop below, `git merge --abort` is called, and the stop is `merge-conflict` with the merge output, as `merge_conflict_stop "at the merge stage"` does today.
3. **Causing commits** (before anything is resolved, while `HEAD` is still the branch's old head): for each conflicted file `git log --format='%h %s' HEAD..origin/<base> -- <file>` (the base commits not in the branch that changed the file); kept in `CONFLICT_CAUSES` (`conflict_causes`: one line per file, the file, a tab, then its commits).
4. **Third conflict** (FR-013): `conflict_resolutions >= 2` → `git merge --abort`, `stop_for_user needs-human merge-conflict` with a comment that lists each conflicting file with its causing commits (`` `file`: `abc1234 subject` ``), and says that the factory resolved 2 conflicts of this change already. Nothing is resolved, committed or counted; the merge agent is not called.
5. `MERGE_RECORD=1` (see agent profile), remove any old `$CHANGE_DIR/merge-resolution.md`, then `resolve_conflicts no-tests` (FR-004). On failure: `git merge --abort` and `update_conflict_stop` (below); nothing committed, count unchanged (FR-014).
6. `commit_base_merge`; `state_set conflict_resolutions n+1`; `update_suite_pending=1`; `update_review_pending=1` when `AGENT_FILES` is not empty; `checkpoint` (pushes the merge, the record and the state); `post_resolution_comment`; return 0 (`MERGE_RECORD` is cleared right after `resolve_conflicts`; an aborted update also puts the record back as the branch has it) (FR-001, FR-009, FR-011, FR-015). Order: the comments come after the push, so a failed comment never loses the update (a failed comment is logged only).

### `resolve_conflicts` (factory.sh), additions to the `no-tests` mode of #197

Behaviour unchanged for `sync_base` and the `any` mode. New output variables, all reset at the start of each call:

- `AGENT_FILES`: the unlocked conflicted files given to the merge agent (empty when only locked files conflicted).
- `MERGE_STOP_KIND` and `MERGE_STOP_NAMES`: set where the function returns 1: `sensitive` (the sensitive file), `locked` (the files in `MERGE_STOP_FILES`, also set for a delete/modify or binary conflict, as `keep_both_locked` already does) and `markers` (the files that still hold markers, found with `git grep -l -E '^(<<<<<<<|=======$|>>>>>>>)'` besides the existing `-n` listing in the log). `MERGE_STOP_FILES` keeps its meaning, so `merge_conflict_stop` and its text for the earlier merges do not change. A merge agent that changed nothing leaves the markers, so it ends as `markers`.

### `update_conflict_stop` (factory.sh)

`stop_for_user needs-human merge-conflict`: "Updating `<branch>` from `<base>` at the merge stage stopped on a conflict that the factory may not resolve: `<kind>` `<files>`", with the kind literal `locked test` (a side changed existing lines of a locked file, or the file was deleted, added on both sides, renamed or binary), `sensitive file` or `markers left` (FR-014), the tail of the merge output, and "Resolve it on the branch and run the factory again." When the merge agent itself failed to finish (it returns non-zero), kind `markers left` is not claimed: the text is the one of `merge_conflict_stop` ("could not resolve").

### Record of the merge agent and the resolution comment

`core/prompts/merge.md` gains a section "Record" that applies only when the run context names `$CHANGE_DIR/merge-resolution.md` (the factory passes `- Write your account to <path>` to `run_agent merge` when `MERGE_RECORD=1`): for each file it resolved, a section

```
## <path>
Resolution: <what was kept from each side, one or two sentences>
Base side kept: <the block (its first line or function) and why the two sides contradict>
```

with one `Base side kept:` line per contradictory block and none when both sides were kept everywhere. Contradictory block: keep the base side (existing rule). The `merge` profile of `tools_for` (lib.sh) adds `Edit($CHANGE_DIR/merge-resolution.md)` when `MERGE_RECORD` is `1`; the profile otherwise stays as it is (only the conflicted files).

`post_resolution_comment` (factory.sh) builds one body and posts it with `issue_comment` and `gh pr comment <pr> --body-file -`:

```
Agent factory: updated `<branch>` from `<base>` at the merge stage; conflict resolution <n> of 2.

### `src/cart.txt`
Caused by: `abc1234 subject`, ...
Resolved: kept both sides (the change's lines, then the base's).        (a file of BOTH_FILES)
Resolved: <the Resolution: text of the record>                          (an agent file; "the merge agent wrote no account" when missing)
⚠️ Base side kept, please review: <the Base side kept: text>            (one line per record line)
```

A missing or unreadable record never stops the run. The record stays in the change folder, overwritten by the next update; the comments keep the history.

### Helpers

- `commit_base_merge`: the last three lines of `sync_base` extracted (relock `tests.lock` when it exists, `git commit -q -m "chore(factory): merge <base> into #<issue> (tests relocked)" -m "Refs: #<issue>"`); `sync_base` calls it. Same commit subject, so `test_ref` (gates.sh) moves to the update merge and the green gate of a later implementation round compares test files with the merged ones. This is the only refactoring: reason, one duplicated sequence; scope, `sync_base`; risk, low (covered by the #197 tests).
- `wait_pr_head <pr>`: polls `gh pr view <pr> --json headRefOid -q .headRefOid` until it equals `git rev-parse HEAD`, every `FACTORY_CHECKS_POLL` seconds up to `FACTORY_CHECKS_GRACE`; an empty answer, an error or the time limit goes on (the checks rules then apply: no checks within the grace count as none). Called right before `checks_gate` in the run in which step 2 ran the suite of an update (a local flag of `stage_merge`); a run without update does not wait.
- `progress_after merge-update` (progress.sh): ` after the update from the base branch`, the name of the new section after `goto_stage … merge-update`.

### Concurrency, errors, compatibility

One run per issue; no concurrent writer to the state. Pushes are plain fast-forward pushes of the merge commit (`checkpoint`); a rejected push dies as today. `gh pr merge --match-head-commit` already guards the merged head. Failures of `gh pr comment` are logged, never stop. `--no-push` runs never reach the update (they exit before it). Old `state.json` files without the new keys behave as "not pending, 0 conflicts".

### Data at risk and rollback

No schema, no deletion. The update adds a merge commit to the change branch; if it is wrong the owner resets the branch to the commit before it (named in the log and in the comment).

## Refactoring

`sync_base`: the relock-and-commit sequence moves to `commit_base_merge` (see Helpers). Nothing else.

## Files to change

- `core/bin/factory.sh`: `stage_merge`, `update_branch`, `update_conflict_stop`, `post_resolution_comment`, `wait_pr_head`, `commit_base_merge`, `sync_base`, `resolve_conflicts`, the `merge-failed` text.
- `core/bin/lib.sh`: the `merge` profile of `tools_for`.
- `core/bin/progress.sh`: `progress_after`.
- `core/prompts/merge.md`: the record.
- `core/docs/WORKFLOW.md`: the `merge` row (branch update and its gate), the paragraph on the merges of the base branch (the merge stage is now real, drop "of #108 once it exists"), `merge-conflict` among the stops of the merge stage, the supervisor section ("`merge-conflict` is not relaunched").
- `docs/OPERATING.md`: the `merge-conflict` row (also at the merge stage: a third conflict, a locked test changed by a side, a sensitive file, markers left); the `merge-failed` row (branch protection, no longer "a conflict"); the paragraph on commenting on a conflicting branch.
- `docs/FUNCTIONAL_SPECIFICATIONS.md`: link to `docs/specifications/merge-update/functional.md`.
- `changelog.d/108.md` (new): the sentence of FR-MERGEUPDATE-018.
- `tests/merge-update.test.sh` (new), `tests/merge-update-docs.test.sh` (new), `tests/supervisor.test.mjs` (a case added).

Issue #225 (FR-MERGEUPDATE-019), a one-line change:

- `core/bin/factory.sh`: `suite_failed_after_update` adds `state_set update_review_pending 0` next to `update_suite_pending 0`. The state is written before `goto_stage`, so a relaunch keeps it. `stage_merge`, `review_after_update` and `update_branch` stay as they are (a later update sets the key again at step 6).
- `changelog.d/225.md` (new): the sentence "After a conflicted update of a ready pull request whose suite fails, the change gets one review round, not two."
- `tests/merge-update.test.sh` (cases added), `tests/merge-update-docs.test.sh` (case added).
- Scope and risk: no refactoring. Risk: an update's agent-resolved files go unreviewed if `implement` never reaches `review`; it always does (`implement` → green gate → `review`), and a stop in between leaves the change at `implement`, not at `merge`.

## Test files per test case

| TC | File |
|---|---|
| TC-001 to TC-019, TC-021 | `tests/merge-update.test.sh` (a bare origin, a clone at the merge stage, the real `factory run`, stubs for `gh` (comments, merge request, checks, `headRefOid`) and `claude`; modes `mergeboth` (keeps both sides and writes the record), `mergebase` (keeps the base side and writes a `Base side kept:` line), `mergemarkers`, `mergenoop`) |
| TC-020 | `tests/supervisor.test.mjs` (`decide` of a `merge-conflict` stop is `none`, `merge-failed` is relaunched) |
| TC-022 to TC-024 | `tests/merge-update-docs.test.sh` (key phrases in `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `changelog.d/`) |
| TC-025 to TC-028 (#225) | `tests/merge-update.test.sh` (same harness; suite stub failing once, then passing; `review` runs counted) |
| TC-029 (#225) | `tests/merge-update-docs.test.sh` (`changelog.d/*.md` sentence, this file's step 2) |

## Technical IDs

- **TS-MERGEUPDATE-001** (`stage_merge` order: update, suite, review, checks, merge; re-entry through the main loop; pending keys): FR-MERGEUPDATE-001, -003, -006, -007, -008.
- **TS-MERGEUPDATE-002** (merge refused → fetch → behind → `update_branch`; else `merge-failed`): FR-MERGEUPDATE-002, -016.
- **TS-MERGEUPDATE-003** (`update_branch` merge, causing commits, resolution through `resolve_conflicts no-tests`, abort on stops): FR-MERGEUPDATE-004, -013, -014.
- **TS-MERGEUPDATE-004** (merge agent record `merge-resolution.md`, `merge` tool profile, prompt): FR-MERGEUPDATE-005.
- **TS-MERGEUPDATE-005** (`conflict_resolutions` in `state.json`, incremented after a resolved conflict, third conflict stop): FR-MERGEUPDATE-011, -012, -013.
- **TS-MERGEUPDATE-006** (review round after agent-resolved files; series check; `stop_back review max-rounds`): FR-MERGEUPDATE-009, -010.
- **TS-MERGEUPDATE-007** (`post_resolution_comment` on the issue and the pull request, flagged base-side blocks): FR-MERGEUPDATE-015.
- **TS-MERGEUPDATE-008** (supervisor unchanged: `merge-conflict` outside `RETRIED`): FR-MERGEUPDATE-017.
- **TS-MERGEUPDATE-009** (documentation, link, changelog fragment): FR-MERGEUPDATE-018.
- **TS-MERGEUPDATE-010** (`suite_failed_after_update` clears `update_review_pending`; no second review round after the implement round; changelog fragment `changelog.d/225.md`): FR-MERGEUPDATE-019.

## Manual follow-ups

None.

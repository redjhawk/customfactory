# Update of a ready pull request at the merge stage

## Purpose

At the `merge` stage the factory only asks GitHub to merge the pull request. When the base branch moved meanwhile and the branch conflicts with it (or branch protection wants it up to date), the merge fails, the run stops as `merge-failed`, and every relaunch by the supervisor fails the same way, because nothing updated the branch. The factory now updates a ready change from the base branch itself, resolves its conflicts under the rules of the earlier merges, checks the result again (suite, pull request checks and, when code was resolved, one more review round) and then merges, so that a ready change reaches the base branch without the owner updating it by hand. Use case of #107 (issue #108).

## Actors

- **Owner**: reads the issue, the pull request and their comments; resolves what the factory leaves to them.
- **Factory**: runs the merge stage, updates the branch, runs the suite, waits for the checks, merges the pull request.
- **Merge agent**: resolves the conflicts of the files the factory does not resolve itself, as in the earlier merges.
- **Supervisor**: relaunches or leaves stopped runs according to their stop reason.

## Definitions

- **Behind**: the base branch has commits that the change's branch does not contain.
- **Branch update**: the merge of the base branch into the change's branch made at the merge stage.
- **Conflict resolution**: a branch update in which at least one file conflicted and every conflict was resolved (by the factory for locked files, see FR-BASEMERGE, or by the merge agent).
- **Agent-resolved file**: a conflicted file of a branch update that the merge agent resolved (every conflicted file except the locked files the factory resolved by keeping both sides).
- **Causing base commits** of a conflicted file: the commits of the base branch, not yet in the change's branch before the update, that changed that file.
- **Contradictory block**: a conflicted block where the change and the base branch give incompatible behaviour, so both sides cannot be kept.

## Scope

- The merge stage of every change that has a pull request, in runs that push.
- The stop comments and the resolution comment of the merge stage.
- The supervisor's handling of `merge-conflict` stops.
- `core/docs/WORKFLOW.md`, `docs/OPERATING.md` and a changelog fragment.

## Exclusions

- Conflicts while the change is in review or in any stage before `merge`: unchanged (the merges before `tests` and before each implementation round stay as they are).
- Branch protection and any merge failure that a branch update does not cure: they stop for the owner as today (`merge-failed`).
- `--no-push` runs: they do not merge, as today.

## Behaviour

### Success flows

1. **Up to date**: the branch is not behind the base branch: the merge stage behaves as today.
2. **Behind, no conflict**: at the start of the merge stage, before the pull request's checks are read, the factory merges the base branch into the branch, pushes it, runs the whole suite, then waits for the checks of the new head commit and merges as today. No review round runs, and the conflict resolution count does not change.
3. **Behind, with conflicts**: the factory resolves the conflicts as in every merge after the TDD red commit (locked files with additions-only conflicts by keeping both sides, every other conflicted file by the merge agent). The merge agent keeps both sides of each conflicted block; on a contradictory block it keeps the base branch's side and records it, with the file and the reason, in the change folder. The factory commits and pushes the merge, adds one to the change's conflict resolution count, and comments on the issue and on the pull request (see Resolution comment). It then runs the whole suite. When at least one file is agent-resolved, it runs one more review round on the updated branch, which goes through triage as any round; otherwise it waits for the checks and merges.
4. **Merge refused because the base moved**: when the merge request fails and the branch is then behind the base branch, the factory makes a branch update as in flows 2 and 3 instead of stopping.
5. After the extra review round, triage without blocking findings returns the change to the merge stage, which starts again from flow 1.

### Resolution comment

Posted on the issue and on the pull request after each conflict resolution at the merge stage. It lists each conflicted file, its causing base commits (short hash and subject) and how it was resolved (kept both sides, or the merge agent's account of its resolution). Each contradictory block where the base branch's side was kept is flagged for the owner to review, with its file and the reason. The run does not stop for it.

### Failure flows

- **Suite fails after the update**: the change goes back to `implement` with the end of the suite's output as blocking findings; the review that follows counts towards the round limit as any review round. That review covers the agent-resolved files of the update, so when triage then returns the change to the merge stage no further review round runs for that update (issue #225).
- **A real check failure after the update**: handled by the existing checks rules (back to `implement` with the check's log, `FACTORY_MAX_CHECKS` times, then the owner).
- **No round left**: when a branch update has agent-resolved files and the current series of review rounds is used up (the rounds since the series began have reached `FACTORY_MAX_ROUNDS`), the merge is pushed, but the run stops with `factory:needs-input`, reason too many rounds, saying the resolved conflict needs a review round; the pull request is not merged. The next run, started by the owner's answer, runs that review round with a new series of rounds.
- **Third conflict**: when a branch update conflicts and the change already has 2 conflict resolutions, the run stops with `factory:needs-human`, reason `merge-conflict`, before resolving anything; the comment names each conflicting file and its causing base commits. Nothing of that merge is committed.
- **Conflict the factory may not resolve**: a conflicted locked file where a side changed existing lines (or that is not a three-way text conflict), a conflicted sensitive file, or conflict markers left after the resolution: the run stops with `merge-conflict`; the comment says which of the three it is (locked test, sensitive file, markers left) and names the file. Nothing of that merge is committed, and the resolution count does not change.
- **Merge agent fails** to resolve the other files: stop with `merge-conflict`, as in the earlier merges.
- **Other merge failures** (branch protection, a failure while the branch is not behind): stop with `merge-failed`, as today.

## Requirements

- **FR-MERGEUPDATE-001**: At the merge stage, before the pull request's checks are read, when the branch is behind the base branch, the factory merges the base branch into the branch and pushes it.
- **FR-MERGEUPDATE-002**: When the merge request fails and the branch is then behind the base branch, the factory makes a branch update instead of stopping with `merge-failed`.
- **FR-MERGEUPDATE-003**: A branch that is not behind the base branch is merged exactly as before this change.
- **FR-MERGEUPDATE-004**: The conflicts of a branch update are resolved under the rules of the merges after the TDD red commit (FR-BASEMERGE-001 to FR-BASEMERGE-008): locked files with additions-only conflicts by the factory, other files by the merge agent.
- **FR-MERGEUPDATE-005**: The merge agent keeps both sides of each conflicted block; on a contradictory block it keeps the base branch's side and records the file, the block and the reason in the change folder.
- **FR-MERGEUPDATE-006**: After every branch update, the whole suite runs on the updated branch; a failure sends the change back to `implement` with the end of the suite's output as blocking findings.
- **FR-MERGEUPDATE-007**: After every branch update whose suite passes, the factory waits for the checks of the updated head commit; their results follow the existing checks rules (FR-CHECKS).
- **FR-MERGEUPDATE-008**: The pull request is merged only after a branch update's suite passed and the checks of the updated head commit are green (or there are none).
- **FR-MERGEUPDATE-009**: A branch update with at least one agent-resolved file is followed by one review round on the updated branch, with triage, before the pull request can be merged. A branch update without agent-resolved files runs no review round.
- **FR-MERGEUPDATE-010**: That review round counts towards the round limit. When the current series of rounds is used up, the run stops with `factory:needs-input`, reason too many rounds, without merging; the update is pushed; the next run started by the owner's answer runs the review round with a new series.
- **FR-MERGEUPDATE-011**: Each branch update with conflicts that the factory resolves adds one to the change's conflict resolution count. A branch update without conflicts, or one that stops, does not change it.
- **FR-MERGEUPDATE-012**: The conflict resolution count is kept in the change's state and survives resumed and relaunched runs.
- **FR-MERGEUPDATE-013**: When a branch update conflicts and the count is already 2, the run stops with `factory:needs-human`, reason `merge-conflict`, before resolving; the comment names each conflicting file and its causing base commits (short hash and subject); nothing of that merge is committed.
- **FR-MERGEUPDATE-014**: A conflict in a branch update that the factory may not resolve stops the run with `merge-conflict`; the comment states its kind — `locked test` (a side changed existing lines, or not a three-way text conflict), `sensitive file`, or `markers left` — and names the file; nothing of that merge is committed.
- **FR-MERGEUPDATE-015**: After each conflict resolution at the merge stage, the factory posts one comment on the issue and one on the pull request listing each conflicted file, its causing base commits and how it was resolved, and flagging, with file and reason, each contradictory block where the base branch's side was kept. The run goes on.
- **FR-MERGEUPDATE-016**: Branch protection and any other merge failure not cured by a branch update stop the run with `merge-failed`, as today.
- **FR-MERGEUPDATE-017**: The supervisor never relaunches a `merge-conflict` stop; it waits for the owner.
- **FR-MERGEUPDATE-018**: `core/docs/WORKFLOW.md` describes the branch update in the merge stage row and its gate, lists `merge-conflict` among the stops of the merge stage, and says in the supervisor section that `merge-conflict` is not relaunched; `docs/OPERATING.md` says what the owner still resolves by hand (a third conflict, a locked test changed by a side, a sensitive file, markers left, branch protection) and drops "a conflict" from the causes of `merge-failed`; a `changelog.d/` fragment says: "A ready pull request whose base branch moved is updated from it, its conflicts resolved, and checked again before it is merged, instead of stopping as `merge-failed`."
- **FR-MERGEUPDATE-019**: The review round FR-MERGEUPDATE-009 requires is satisfied by the first review round that runs after the branch update, whatever sent the change to it. When the suite fails after a branch update with agent-resolved files, the review round after the `implement` round is that round: once its triage returns the change to the merge stage, the factory runs no further review round for that update and goes on to the checks and the merge. A later branch update with agent-resolved files requires its own review round again. A `changelog.d/` fragment says: "After a conflicted update of a ready pull request whose suite fails, the change gets one review round, not two."

## Acceptance criteria

- PR ready, the base moved without touching its files → branch updated, suite and checks pass, PR merged, no review round, count unchanged.
- PR ready, the base changed a line the change also changed in `core/bin/lib.sh` → the merge agent resolves it, the resolution comment is on the issue and the PR, suite and checks pass, one more review round, then merged; the count is 1.
- After the update the suite fails → back to `implement` with the suite's output in the blocking findings.
- After an update with an agent-resolved file the suite fails, `implement` fixes it, the review round and triage pass and the suite is then green → the run has exactly one review round after the update, and the pull request is merged without another one (FR-MERGEUPDATE-019).
- After the update a check really fails → back to `implement` with the check's log, as today.
- A third conflict on the same change, also across resumed runs → stop `merge-conflict` naming the files and the causing base commits; nothing committed.
- A conflict in a locked test file where the base changed an existing line → stop `merge-conflict`, naming the file as a locked test.
- A conflict in a sensitive file → stop `merge-conflict`, naming it as a sensitive file.
- Branch protection refuses the merge of an up-to-date branch → stop `merge-failed`, as today.
- A conflict resolved on a change whose current series already used its 3 rounds → stop `needs-input`, too many rounds; not merged.
- A conflict resolved by keeping the base's side of a contradictory block → the resolution comment flags that block, and the run goes on.
- The supervisor sees a `merge-conflict` stop → no relaunch.

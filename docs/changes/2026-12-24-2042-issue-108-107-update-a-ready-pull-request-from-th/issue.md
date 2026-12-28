# Issue #108 [#107] Update a ready pull request from the base branch and resolve its conflicts before merging it

Part of #107

**Outcome**
A change that is ready to merge reaches the base branch even when the base moved meanwhile, without the owner updating its branch by hand.

**Situation**
The factory merges the base into the change branch before `tests` and before `implement`, and a merge agent resolves conflicts there (except in locked tests, sensitive files, or markers left). At the `merge` stage it only runs `gh pr merge`. A failure stops it as `needs-human` (`merge-failed`). The supervisor relaunches a `merge-failed` stop after 15, 30 and 45 minutes, but the branch is unchanged, so each relaunch fails on the same conflict before the change is left to the owner.

**Visible behavior**
- At the `merge` stage, when the branch is behind the base or the merge fails on a conflict, the factory merges the base into the branch.
- Conflicts are resolved by the merge agent, under the same rules as the earlier merges.
- After the merge it runs the whole suite and waits for the pull request's checks again.
- If the resolution changed code of the change's implementation, it runs one more `review` round.
- A suite or check failure after the update sends the change back to `implement` with the failure, within the existing round limit.
- A branch that is only behind, with no conflict, is updated and continues. That does not count as a conflict attempt.
- After 2 conflict resolutions on a change, a third conflict stops it as `needs-human` (`merge-conflict`), naming the conflicting files and the base commits that caused them.
- A conflict in a locked test or a sensitive file, or markers left by the agent, stops it for the owner, saying which of the three it is and in which file.
- Branch protection and any other merge failure stop for the owner, as today.
- When the factory resolves a conflict at the merge stage, it comments on the issue and the pull request: the conflicting files, the base commits that caused them, and how each was resolved. A block where it kept the base's side on contradictory behaviour is flagged for the owner to review. The run does not stop for it.

**Decision rules**
1. The resolution keeps both sides; on a contradictory behaviour it keeps the base's side and says so in the change folder.
2. The pull request is merged only with a green suite and green checks on the updated branch.
3. The conflict attempt counter is kept per change and survives resumed runs.
4. The extra `review` round after a resolution that changed the implementation counts towards the round limit (`FACTORY_MAX_ROUNDS`). With no round left, the change stops for the owner (`needs-input`, too many rounds) instead of merging unreviewed code.
5. The supervisor does not relaunch a `merge-conflict` stop; it waits for the owner.

**Acceptance examples**
- PR ready, base moved without touching its files → branch updated, checks pass, PR merged, no review round.
- PR ready, base changed a line the change also changed in `core/bin/lib.sh` → conflict resolved, suite and checks pass, one more review round, then merged.
- After the update the suite fails → back to `implement` with the failure.
- Third conflict on the same change → stop `merge-conflict` with files and base commits.
- Conflict in a locked test file → stop for the owner, naming the file as a locked test.
- Branch protection refuses the merge → stop `merge-failed`, as today.
- Conflict resolved on a change that already used its 3 rounds → stop `needs-input`, too many rounds; not merged.
- Conflict resolved by keeping the base's side of a block → the comment on the issue flags that block.

**Feature path**
1. Bring a change to the `merge` stage, then push a conflicting commit to the base → run the factory → the branch is updated, the conflict resolved, checks rerun, and the PR merged.
2. Repeat with a conflict in a locked test → the run stops for the owner, naming that file.

**Out of scope**
- Conflicts while the change is in review, before the `merge` stage.

**Documentation**
- `core/docs/WORKFLOW.md`: the `merge` stage row and gate, the stops list (`merge-conflict` now also at merge).
- `docs/OPERATING.md`: what the owner still has to resolve by hand.
- `core/docs/WORKFLOW.md` (supervisor section): `merge-conflict` is not relaunched.
- `CHANGELOG.md` entry.

**Depends on**
- nothing.



## Comments by trusted authors


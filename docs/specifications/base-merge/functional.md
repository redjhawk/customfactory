# Merge of the base branch after the TDD red commit

## Purpose

After the TDD red commit, the factory merges the base branch into the change before each implementation round (and, once #108 exists, at the merge stage). Today any conflict in a locked test file stops the run for the owner (`merge-conflict`), because the merge agent must not rewrite the tests the change was built against. The conflicts seen so far (#154, #158) were two lists of new cases added at the same place, where keeping both is the only answer. The factory now resolves such a conflict of additions only by itself, keeps the tests locked and goes on; it still stops when a side changed existing test lines. Use case of #196 (issue #197).

## Actors

- **Owner**: reads the progress comment, the run's log and the stop comment; resolves the conflicts the factory leaves to them.
- **Factory**: merges the base branch into the change, resolves the conflicts it may resolve, relocks the tests and runs the suite.
- **Merge agent**: resolves the conflicts of the other files of the merge, as today.

## Definitions

- **Locked file**: a file the tests lock covers after the TDD red commit: a test file (matching the project's test file pattern) or a file matched by `FACTORY_LOCKED_EXTRA`.
- **Conflicted block**: one region of a file that the merge could not combine, with three versions: the common ancestor's lines, the change's lines and the base branch's lines.
- **Additions-only conflict**: a conflicted block where both the change's lines and the base branch's lines contain every line of the ancestor's version of the block, unchanged and in the same order; each side only inserted lines. A block with an empty ancestor version (both sides inserted at the same place) is one.

## Scope

- Every merge of the base branch into the change made after the TDD red commit: the merge before each implementation round, and the merge stage of #108 once it exists.
- The stop comment, the progress comment and the run's log for such a merge.
- `core/docs/WORKFLOW.md`, the `merge-conflict` row of `docs/OPERATING.md` and a changelog fragment.

## Exclusions

- Conflicts in locked files where a side removed or changed a line of the ancestor's version: they stay with the owner.
- Updating a ready pull request at the merge stage: that is #108.
- The merge before the tests stage (before the TDD red commit): unchanged, the merge agent resolves every file there.
- Conflicts that are not conflicted blocks of a file present in all three versions (a file deleted on one side and changed on the other, added on both sides, renamed, or binary): unchanged, the run stops for the owner when the file is a locked file.

## Behaviour

### Success flows

- Every conflicted block of every conflicted locked file is an additions-only conflict, nothing else stops the merge: the factory resolves each block by writing the change's lines, then the base branch's lines, dropping no line of either side. Conflicts in other files go to the merge agent as today. The merge commit becomes the test reference, the tests lock is recomputed from it, and the run goes on to the implementation as after a merge without conflicts.
- The run's log and the progress comment name each locked file merged by keeping both sides.
- The whole suite then runs as usual; a test that fails after the merge goes through the existing paths (back to the implementation, or a test problem).

### Failure flows

- A conflicted block of a locked file in which either side removed or changed a line of the ancestor's version: the run stops with `merge-conflict`, as today; the stop comment names each such file and says that a side changed existing test lines. The merge agent is not run and nothing of the merge is committed.
- A conflicted sensitive file, conflict markers left in any file after the resolution, or a merge agent that cannot resolve the other files: the run stops with `merge-conflict` as today, whatever the locked files.

## Requirements

- **FR-BASEMERGE-001**: In a merge of the base branch after the TDD red commit, a conflicted locked file (test file or `FACTORY_LOCKED_EXTRA` file) whose every conflicted block is an additions-only conflict is resolved by the factory, never by the merge agent.
- **FR-BASEMERGE-002**: Each such block is resolved to the change's lines followed by the base branch's lines; every line of both sides is in the result, in its side's order; the lines outside conflicted blocks are those of the merge.
- **FR-BASEMERGE-003**: "Additions-only" is decided per conflicted block against the common ancestor: both sides keep every ancestor line of the block unchanged and in order. A block with an empty ancestor version qualifies.
- **FR-BASEMERGE-004**: When any conflicted block of a locked file has an ancestor line removed or changed by either side, the run stops with `merge-conflict`; the stop comment names each such file and says that a side changed existing test lines; the merge is not committed.
- **FR-BASEMERGE-005**: A conflict in a locked file that is not a conflicted block of a file present in the ancestor, the change and the base branch (delete/modify, add/add, rename, binary) stops the run with `merge-conflict`, naming the file.
- **FR-BASEMERGE-006**: Conflicts in files that are not locked files go to the merge agent as today, in the same merge as the locked files resolved by the factory.
- **FR-BASEMERGE-007**: A conflicted sensitive file, or conflict markers left in any conflicted file after the resolution, stops the run with `merge-conflict` as today, even when every locked file was resolved by keeping both sides.
- **FR-BASEMERGE-008**: After a merge resolved under FR-BASEMERGE-001, the merge commit becomes the test reference and the tests lock is recomputed from it, as after a merge without conflicts; the run continues with the implementation round.
- **FR-BASEMERGE-009**: The run's log and the progress comment name each locked file merged by keeping both sides.
- **FR-BASEMERGE-010**: The same rules apply to every merge of the base branch made after the TDD red commit, including the merge stage of #108 once it exists. The merge before the tests stage is unchanged.
- **FR-BASEMERGE-011**: `core/docs/WORKFLOW.md` says where the base branch is merged and that a conflict of additions only in a locked test file is resolved by keeping both sides, the change's lines first; the `merge-conflict` row of `docs/OPERATING.md` says the owner is asked about a locked test file only when a side changed existing test lines; a `changelog.d/` fragment says: "A conflict in a locked test file where the change and the base branch only added lines is resolved by keeping both sides, instead of stopping the run."

## Acceptance criteria

- The change appends cases for #158 at the end of `tests/priority-migration.test.sh`, `main` appends cases for #157 at the same place → the file holds both, #158's first; the tests lock is recomputed from the merge commit; the implementation continues; the log and the progress comment name the file.
- The change adds `tests/interview.test.sh` to a list line that `main` also extended → that line is a changed ancestor line on both sides → stop `merge-conflict`, the comment names the file and says a side changed existing test lines.
- The change adds a case, `main` rewrites an existing helper in the same block → stop `merge-conflict`, naming the file.
- A conflict of additions in a locked test plus one in `CHANGELOG.md` → the test file merged with both sides, `CHANGELOG.md` resolved by the merge agent, the run continues.
- A conflict of additions in a locked test plus a conflict in a sensitive file → stop `merge-conflict`, as today.
- A conflict of additions in a `FACTORY_LOCKED_EXTRA` file → merged with both sides, the change's lines first, without the merge agent.
- A test file deleted on the change and edited on `main` → stop `merge-conflict`, naming the file.

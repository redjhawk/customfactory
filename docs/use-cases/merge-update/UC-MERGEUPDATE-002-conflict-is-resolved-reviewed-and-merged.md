# UC-MERGEUPDATE-002 A conflict of the update is resolved, reviewed once more and merged

**Covers:** FR-MERGEUPDATE-001, FR-MERGEUPDATE-004, FR-MERGEUPDATE-005, FR-MERGEUPDATE-006, FR-MERGEUPDATE-007, FR-MERGEUPDATE-008, FR-MERGEUPDATE-009, FR-MERGEUPDATE-011, FR-MERGEUPDATE-012, FR-MERGEUPDATE-015

## Actor

Factory; merge agent; owner (reads the comment).

## Preconditions

- A change is at the `merge` stage, behind the base branch.
- The base changed a line the change also changed (for example in `core/bin/lib.sh`).
- The change has fewer than 2 conflict resolutions.

## Main flow

1. The factory merges the base branch into the branch and the merge conflicts.
2. The factory resolves the locked files with additions-only conflicts by keeping both sides; the merge agent resolves every other conflicted file, keeping both sides of each block.
3. The factory commits and pushes the merge and adds one to the change's conflict resolution count, kept in the change's state.
4. The factory comments on the issue and on the pull request: each conflicted file, its causing base commits (short hash and subject) and how it was resolved.
5. The factory runs the whole suite; it passes.
6. Because the merge agent resolved at least one file, the factory runs one more review round on the updated branch, with triage.
7. Triage has no blocking findings and returns the change to the merge stage, which starts again as in UC-MERGEUPDATE-001: the branch is not behind, checks are green, the pull request is merged.

## Alternative and error flows

- **A1, only locked files conflicted and the factory kept both sides:** no file is agent-resolved, so no review round runs; the factory waits for the checks and merges.
- **A2, the merge agent fails to resolve a file:** the run stops with `merge-conflict`, as in the earlier merges.
- **A3, a block is contradictory:** see UC-MERGEUPDATE-009.
- **A4, the run is resumed or relaunched after step 3:** the count stays, so the next conflict counts as the following one.

## Postconditions

- The pull request is merged with a green suite, green checks and a review of the resolution.
- The conflict resolution count is one higher.
- The owner can read how each conflict was resolved on the issue and the pull request.

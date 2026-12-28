# UC-BASEMERGE-003 Other conflicts of the same merge are handled as today

**Covers:** FR-BASEMERGE-006, FR-BASEMERGE-007

## Actor

Factory; merge agent; owner (only when the run stops).

## Preconditions

- A change is past its TDD red commit; merging the base branch conflicts in a locked test file whose blocks are all additions-only.
- The merge also conflicts in at least one other file (for example `CHANGELOG.md`, or a sensitive file).

## Main flow

1. The factory merges the base branch into the change.
2. The factory resolves the locked test file by keeping both sides, the change's lines first.
3. The merge agent resolves the other, non-locked conflicted files in the same merge, as today.
4. No conflict markers remain and no sensitive file was conflicted. The factory commits the merge, makes it the test reference and recomputes the tests lock.
5. The run's log and the progress comment name the locked file merged by keeping both sides, and the run goes on.

## Alternative and error flows

- **A1, a sensitive file is conflicted:** the run stops with `merge-conflict` as today, although the locked file could be merged.
- **A2, conflict markers remain in any file after the resolution:** the run stops with `merge-conflict` as today.
- **A3, the merge agent cannot resolve the other files:** the run stops with `merge-conflict` as today.

## Postconditions

- On success: the locked file holds both sides, the other files are resolved by the merge agent, and the run continues.
- On a stop: nothing of the merge is committed.

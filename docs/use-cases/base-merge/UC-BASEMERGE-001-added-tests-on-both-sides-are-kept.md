# UC-BASEMERGE-001 Test cases added on both sides are kept

**Covers:** FR-BASEMERGE-001, FR-BASEMERGE-002, FR-BASEMERGE-003, FR-BASEMERGE-008, FR-BASEMERGE-009, FR-BASEMERGE-010

## Actor

Factory; owner (reads the progress comment and the run's log).

## Preconditions

- A change is past its TDD red commit: its test files are locked.
- The change appended test cases at some place of a locked test file (or of a `FACTORY_LOCKED_EXTRA` file), and the base branch appended other cases at the same place since.
- Every conflicted block of that file is an additions-only conflict: both sides keep every common-ancestor line of the block unchanged and in order (a block whose ancestor version is empty qualifies).

## Main flow

1. Before an implementation round, the factory merges the base branch into the change and the merge conflicts in the locked file.
2. The factory checks each conflicted block against the common ancestor and finds only additions on both sides.
3. The factory resolves each block to the change's lines followed by the base branch's lines, dropping no line of either side. Lines outside the conflicted blocks are those of the merge. The merge agent does not touch the file.
4. The factory commits the merge. The merge commit becomes the test reference and the tests lock is recomputed from it.
5. The run's log and the progress comment name the file as merged by keeping both sides.
6. The run goes on with the implementation round, and the whole suite runs as usual.

## Alternative and error flows

- **A1, the file is a `FACTORY_LOCKED_EXTRA` file:** handled as a locked test file, without the merge agent.
- **A2, the merge happens at the merge stage of #108 (once it exists):** the same rules apply to any merge of the base branch after the TDD red commit.
- **A3, the merge before the tests stage:** unchanged, the merge agent resolves every file.
- **A4, a test fails after the merge:** it goes through the existing paths (back to the implementation, or a test problem).

## Postconditions

- The locked file holds the cases of both sides, the change's first.
- `tests.lock` matches the merge commit; the run was not stopped for the owner.
- The owner can see from the comment and the log which files were merged this way.

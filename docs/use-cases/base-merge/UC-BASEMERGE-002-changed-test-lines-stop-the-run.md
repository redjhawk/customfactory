# UC-BASEMERGE-002 A side that changed existing test lines stops the run

**Covers:** FR-BASEMERGE-003, FR-BASEMERGE-004, FR-BASEMERGE-005

## Actor

Factory; owner (resolves the conflict).

## Preconditions

- A change is past its TDD red commit; merging the base branch conflicts in a locked file.
- Either (a) a conflicted block has a common-ancestor line removed or changed by the change or by the base branch (for example both extended the same list line, or the base branch rewrote a helper the change relies on), or (b) the conflict is not a conflicted block of a file present in the ancestor, the change and the base branch (deleted on one side and edited on the other, added on both sides, renamed, binary).

## Main flow

1. The factory merges the base branch into the change and the merge conflicts in the locked file.
2. The factory checks the conflicted blocks against the common ancestor and finds a changed or removed ancestor line, or a conflict that is not a block.
3. The factory does not run the merge agent and commits nothing of the merge.
4. The run stops with `merge-conflict`.
5. The stop comment names each such file. For case (a) it says that a side changed existing test lines.
6. The owner resolves the conflict and relaunches the run.

## Alternative and error flows

- **A1, several locked files conflict:** the stop comment names every file that cannot be kept by both sides, even when others could be.
- **A2, a block of the file is additions-only, another is not:** the file is not merged automatically; the run stops.

## Postconditions

- Nothing of the merge is committed; the tests stay locked as before.
- The owner knows from the comment which files to resolve and why.

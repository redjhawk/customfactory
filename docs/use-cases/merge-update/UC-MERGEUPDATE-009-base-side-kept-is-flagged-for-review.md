# UC-MERGEUPDATE-009 A block resolved by keeping the base's side is flagged

**Covers:** FR-MERGEUPDATE-005, FR-MERGEUPDATE-015

## Actor

Merge agent; factory; owner.

## Preconditions

- A branch update at the `merge` stage conflicts, and one block gives behaviour incompatible with the base branch's, so both sides cannot be kept.

## Main flow

1. The merge agent keeps the base branch's side of that block.
2. It records the file, the block and the reason in the change folder.
3. The factory posts the resolution comment on the issue and on the pull request, listing every conflicted file as in UC-MERGEUPDATE-002 and flagging that block with its file and the reason, for the owner to review.
4. The run goes on: suite, checks, review round, merge.

## Alternative and error flows

- **A1, no block is contradictory:** the comment has no flag.

## Postconditions

- The owner sees which behaviour of the change was dropped, without the run having stopped.

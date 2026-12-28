# UC-MERGEUPDATE-007 A resolved conflict with no review round left stops for the owner

**Covers:** FR-MERGEUPDATE-009, FR-MERGEUPDATE-010

## Actor

Factory; owner.

## Preconditions

- A change at the `merge` stage whose current series of review rounds reached `FACTORY_MAX_ROUNDS`.
- The branch update conflicts and the merge agent resolves at least one file; the suite passes.

## Main flow

1. The factory commits and pushes the resolution, comments as in UC-MERGEUPDATE-002 and runs the suite.
2. The factory finds that the extra review round has no round left.
3. The run stops with `factory:needs-input`, reason too many rounds, saying the resolved conflict needs a review round.
4. The pull request is not merged.
5. The owner answers; the next run runs the review round with a new series of rounds, then goes on as in UC-MERGEUPDATE-002.

## Alternative and error flows

- **A1, only locked files conflicted and were kept by both sides:** no review round is needed, so the change is not stopped for rounds.

## Postconditions

- Unreviewed resolved code is never merged; the update stays pushed.

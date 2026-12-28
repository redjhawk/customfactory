# UC-MERGEUPDATE-004 The suite or a check fails after the update

**Covers:** FR-MERGEUPDATE-006, FR-MERGEUPDATE-007, FR-MERGEUPDATE-008

## Actor

Factory.

## Preconditions

- A branch update was pushed at the `merge` stage (with or without conflicts).

## Main flow

1. The factory runs the whole suite on the updated branch and it fails.
2. The factory does not merge. It sends the change back to `implement` with the end of the suite's output as blocking findings.
3. The review that follows counts towards the round limit as any review round. It covers the agent-resolved files of the update (the changes since the last reviewed head, merge commit included).
4. When the change returns to the merge stage, the factory checks the branch again (behind or not) and goes on as in UC-MERGEUPDATE-001. It does not run a second review round for the same update: a suite failure after an agent-resolved update, then green, gives one review round only (issue #225).

## Alternative and error flows

- **A0, the base moves again and the new update has agent-resolved files:** that new update gets its own review round, as in UC-MERGEUPDATE-002.
- **A1, the suite passes and a check really fails:** the existing checks rules apply: back to `implement` with the check's log, up to `FACTORY_MAX_CHECKS` times, then the owner.
- **A2, a check is cancelled or usage-limited:** handled by the existing checks rules.

## Postconditions

- The pull request is not merged with a red suite or red checks.

# UC-PROGRESS-004: The change goes back to an earlier stage

**Covers:** FR-PROGRESS-014

## Actor

Owner.

## Preconditions

- A change that reached `triage` in round 1; the progress comment shows the round 1 section with `✅` stages and links.

## Main flow

1. The triage sends the change back to `implement`.
2. The factory edits the comment and adds a section below the first, headed `Round 2 · back to implement after triage`. It lists `implement` to `merge`, with the same skip rules.
3. The round 1 section stays with its states and links; its `merge`, which had not run, shows `~~merge~~ not reached`.
4. As round 2 runs, only the new section's lines change.

## Alternative and error flows

- **1a. A test problem sends the change to `tests`:** heading `Round 1 · back to tests after a test problem`.
- **1b. Verify or the pull request's checks fail:** heading ends `after verify` or `after the pull request's checks`.
- **1c. The owner moves the stage back by hand:** the section is headed `Round <r> · back to <stage>` with no cause.

## Postconditions

- The owner sees every round, earlier ones unchanged, and the running stage in the last section.

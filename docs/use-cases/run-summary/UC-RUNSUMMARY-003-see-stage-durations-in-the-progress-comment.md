# UC-RUNSUMMARY-003: See the duration of each finished stage in the progress comment

**Covers:** FR-RUNSUMMARY-010, FR-RUNSUMMARY-011

## Actor

Owner.

## Preconditions

- A factory run (in GitHub Actions or locally) with a progress comment on its issue.

## Main flow

1. A stage finishes: `tests` passes after 4 minutes, `implement` fails its gate after 12 minutes.
2. The factory edits the progress comment.
3. The owner reads on the issue `✅ tests (4m)` and `❌ implement (12m) gate failed`, with the duration in parentheses right after the stage name.

## Alternative and error flows

- **3a. A stage with several attempts** (`tests` fails after 3 minutes, then passes after 5): the line shows the sum, `✅ tests (8m)`.
- **3b. A stage stopped in one run and resumed in the next:** the line shows no duration while running again, then the sum of both runs' attempts once finished.
- **3c. A stage stopped waiting for the owner:** `⏸ spec (3m)`.
- **3d. Running, pending and skipped stages:** no duration.
- **3e. The duration cannot be known:** the stage line shows no duration.

## Postconditions

- Every passed, failed or stopped stage line of the comment carries its total duration; the rest of the comment is unchanged.

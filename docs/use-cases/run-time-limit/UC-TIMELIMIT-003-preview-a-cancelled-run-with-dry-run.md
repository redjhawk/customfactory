# UC-TIMELIMIT-003 Preview the decision on a cancelled run with `--dry-run`

**Covers:** FR-TIMELIMIT-008

## Actor

Owner.

## Preconditions

- An issue has a stage label and its last factory run ended `cancelled` with no stop marker after it, as with #129 (cancelled at 240 minutes).

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The output shows the decision and the summary a real pass would give: a relaunch (or the wait before the retry) for a run cut by its time limit, `cancelled by hand, waiting for the owner` for a run cancelled by hand.
3. Nothing is launched, labelled or commented on GitHub.

## Alternative and error flows

- **A1, a stop marker came after the run:** the preview shows the stop marker's decision.

## Postconditions

- GitHub is unchanged; the owner knows what the next real pass will do.

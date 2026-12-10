# UC-LOGGROUP-002: Find a retried stage or a later round in the log

**Covers:** FR-LOGGROUP-004, FR-LOGGROUP-005, FR-LOGGROUP-006, FR-LOGGROUP-008

## Actor

Owner.

## Preconditions

- A run in GitHub Actions in which a stage failed its gate and ran again, or in which the triage sent the change back to an earlier stage.

## Main flow (retry after a gate failure)

1. The owner opens the `Factory` step.
2. A stage that failed its gate once and then passed shows two groups, for example `tests · attempt 1 · round 1` and `tests · attempt 2 · round 1`.
3. The owner expands attempt 1. The gate failure is the last line in the group.
4. The owner expands attempt 2 to see the passing attempt.

## Alternative and error flows

- **2a. `implement` needs several attempts:** one group per attempt. Each time the stage runs again the attempt count starts at 1.
- **2b. The triage of round 1 sends the change back to `implement`**, which passes on its second attempt: the log shows `implement · attempt 1 · round 2` and `implement · attempt 2 · round 2`. Stages up to and including the first `review` and `triage` are in round 1.

## Postconditions

- The owner told the attempts and rounds apart from the group names alone.

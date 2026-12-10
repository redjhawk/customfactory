# UC-PROGRESS-005: Local runs and a comment that cannot be updated

**Covers:** FR-PROGRESS-015, FR-PROGRESS-016, FR-PROGRESS-017

## Actor

Owner.

## Preconditions

- A factory run on an issue, either local or in GitHub Actions.

## Main flow (local run)

1. The owner runs `factory run <issue>` on their machine.
2. The factory keeps the issue's progress comment as in GitHub Actions: same stage lines, states and rounds.
3. The lines the local run updates have no link; lines from earlier Actions runs keep theirs.

## Alternative and error flows

- **1a. The run uses `--no-push`:** the factory posts and edits no progress comment.
- **2a. GitHub refuses the edit, the network fails, or the comment cannot be read:** the factory logs one line saying so, the stage goes on, and the next update tries again. The run is not stopped or failed.
- **2b. The comment is posted or edited:** this never starts a factory run.

## Postconditions

- The run's outcome does not depend on the progress comment.

# UC-SPLITCLOSE-002 A run that merges the last component closes the split issue at once

**Covers:** FR-SPLITCLOSE-004, FR-SPLITCLOSE-005, FR-SPLITCLOSE-011

## Actor

Factory run; supervisor.

## Preconditions

- An open split issue has component sub-issues. All but one are finished.
- The factory run of the last open component reaches its merge stage.

## Main flow

1. The run merges the component's pull request. Its sub-issue closes.
2. The run finds that every component sub-issue of the split issue is finished.
3. The run posts the split closing comment, the same as the supervisor would, and closes the split issue.
4. On its next pass, the supervisor finds the split issue closed and changes nothing.

## Alternative and error flows

- **A1, another component was closed as not planned:** the comment starts `Every component of this change is finished; <k> of <n> merged.` and does not say that every component is merged (see UC-SPLITCLOSE-003).
- **A2, the run cannot close the split issue:** the run goes on as today. The supervisor's next pass closes the split issue by the same rules, without a second comment when the run's comment was posted.

## Postconditions

- The split issue is closed in the run, with one split closing comment.

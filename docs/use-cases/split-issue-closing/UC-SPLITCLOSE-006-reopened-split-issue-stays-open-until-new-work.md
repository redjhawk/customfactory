# UC-SPLITCLOSE-006 A reopened split issue stays open until it has new work

**Covers:** FR-SPLITCLOSE-007, FR-SPLITCLOSE-005

## Actor

Owner; supervisor.

## Preconditions

- The factory closed a split issue with a split closing comment that lists all its components.

## Main flow

1. The owner reopens the split issue.
2. On its next pass, the supervisor finds that every component sub-issue is listed in the latest split closing comment. The split issue stays open, with no comment and no summary line about closing.
3. The owner adds a new component sub-issue; it is merged.
4. On its next pass, the supervisor finds a finished component not listed in the latest comment, and all components finished.
5. It posts a new split closing comment that lists every component, and closes the split issue.

## Alternative and error flows

- **A1, closed by an earlier factory version:** the comment reads `Every component of this change is merged; the last one was #<n>.` It counts as listing every component sub-issue opened before it, so the reopened split issue stays open until it has a newer sub-issue.
- **A2, the new sub-issue is still open:** the split issue stays open, as in UC-SPLITCLOSE-005.

## Postconditions

- A reopened split issue is closed again only for new work, with a new comment.

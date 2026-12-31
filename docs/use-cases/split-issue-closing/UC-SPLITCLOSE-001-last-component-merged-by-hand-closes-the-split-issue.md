# UC-SPLITCLOSE-001 The last component merged by hand closes the split issue

**Covers:** FR-SPLITCLOSE-001, FR-SPLITCLOSE-002, FR-SPLITCLOSE-003, FR-SPLITCLOSE-005, FR-SPLITCLOSE-009, FR-SPLITCLOSE-013

## Actor

Owner; supervisor.

## Preconditions

- An open split issue has three component sub-issues. Two were merged by factory runs. The third stopped as `one-way`, so the factory left its pull request to the owner.
- An issue is stopped with `waiting-issue` on the split issue.

## Main flow

1. The owner merges the pull request of the third component by hand. Its sub-issue closes.
2. On its next pass, the supervisor finds that every component sub-issue of the split issue is finished and at least one is merged.
3. The supervisor posts the split closing comment. Its first line is `Every component of this change is merged.`; below it, one line per component in ascending number order, each with its number, title and `merged in #<pr>`.
4. The supervisor closes the split issue without waiting for a release.
5. The summary has `#<n> split issue closed, 3 of 3 components merged`.
6. The issue stopped with `waiting-issue` resumes under the waiting-issue place rules once a place is free. The owner does nothing.

## Alternative and error flows

- **A1, no place is free:** the waiting issue stays stopped until a place is free, as the waiting-issue rules say.

## Postconditions

- The split issue is closed with one split closing comment that lists three merged components.
- The owner did not close the split issue by hand.

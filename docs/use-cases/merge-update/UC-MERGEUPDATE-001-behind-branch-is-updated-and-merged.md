# UC-MERGEUPDATE-001 A ready branch that is only behind is updated and merged

**Covers:** FR-MERGEUPDATE-001, FR-MERGEUPDATE-003, FR-MERGEUPDATE-006, FR-MERGEUPDATE-007, FR-MERGEUPDATE-008, FR-MERGEUPDATE-009, FR-MERGEUPDATE-011

## Actor

Factory.

## Preconditions

- A change is at the `merge` stage with a pull request.
- The base branch has commits the branch does not contain, and none touches a file the change touched.

## Main flow

1. The factory finds the branch behind the base branch before it reads the pull request's checks.
2. The factory merges the base branch into the branch without conflict and pushes it.
3. The factory runs the whole suite on the updated branch; it passes.
4. The factory waits for the checks of the new head commit; they are green (or there are none).
5. The factory merges the pull request.

## Alternative and error flows

- **A1, the branch is not behind:** nothing is updated; the merge stage behaves as before this change (FR-MERGEUPDATE-003).
- **A2, the suite or a check fails:** see UC-MERGEUPDATE-004.

## Postconditions

- The pull request is merged only after the suite and the checks passed on the updated branch.
- No review round ran; the conflict resolution count is unchanged.

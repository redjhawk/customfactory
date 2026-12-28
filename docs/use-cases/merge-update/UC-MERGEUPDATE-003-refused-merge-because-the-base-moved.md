# UC-MERGEUPDATE-003 A merge refused because the base moved is cured by an update

**Covers:** FR-MERGEUPDATE-002, FR-MERGEUPDATE-001, FR-MERGEUPDATE-004, FR-MERGEUPDATE-016

## Actor

Factory.

## Preconditions

- A change is at the `merge` stage; the branch was not behind when the stage started, then the base moved.

## Main flow

1. The factory asks GitHub to merge the pull request and the request fails.
2. The factory finds the branch now behind the base branch.
3. Instead of stopping with `merge-failed`, the factory makes a branch update: UC-MERGEUPDATE-001 when it merges without conflict, UC-MERGEUPDATE-002 when it conflicts.

## Alternative and error flows

- **A1, the branch is not behind** (branch protection or another failure): the run stops with `merge-failed`, as today (UC-MERGEUPDATE-008).

## Postconditions

- A refusal caused by a moved base no longer stops the run.

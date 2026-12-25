# UC-MERGEUPDATE-008 Branch protection and other merge failures stop as today

**Covers:** FR-MERGEUPDATE-003, FR-MERGEUPDATE-016

## Actor

Factory; owner.

## Preconditions

- A change is at the `merge` stage and the branch is not behind the base branch.

## Main flow

1. The factory asks GitHub to merge the pull request and it fails (for example branch protection refuses it).
2. The factory finds the branch not behind, so no update can cure the failure.
3. The run stops with `factory:needs-human`, reason `merge-failed`.
4. The owner handles the cause (for example the protection rule).

## Alternative and error flows

- **A1, the failure also leaves the branch behind:** a branch update is made first (UC-MERGEUPDATE-003); if the merge still fails on the updated branch, the run stops with `merge-failed`.

## Postconditions

- The stop reason and its handling are as before this change.

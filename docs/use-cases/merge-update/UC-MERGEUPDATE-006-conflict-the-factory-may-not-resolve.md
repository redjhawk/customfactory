# UC-MERGEUPDATE-006 A conflict the factory may not resolve names its kind and file

**Covers:** FR-MERGEUPDATE-004, FR-MERGEUPDATE-011, FR-MERGEUPDATE-014, FR-MERGEUPDATE-017

## Actor

Factory; supervisor; owner.

## Preconditions

- A change is at the `merge` stage, behind the base branch, with fewer than 2 conflict resolutions.
- The merge conflicts in one of: a locked test file where a side changed existing lines (or that is not a three-way text conflict); a sensitive file; a file where the merge agent left conflict markers.

## Main flow

1. The factory merges the base branch and the merge conflicts.
2. The factory (or, for markers, the check after the merge agent) finds the conflict it may not resolve.
3. Nothing of the merge is committed.
4. The run stops with `merge-conflict`.
5. The comment says the kind: `locked test`, `sensitive file` or `markers left`, and names the file.
6. The supervisor does not relaunch the stop.
7. The owner resolves the file by hand and relaunches the run.

## Alternative and error flows

- **A1, several files of different kinds:** the comment names each file with its kind.
- **A2, the merge agent fails without leaving markers:** the run stops with `merge-conflict`, as in the earlier merges.

## Postconditions

- The conflict resolution count does not change.
- The owner knows the kind and the file.

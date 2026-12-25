# UC-MERGEUPDATE-005 A third conflict stops the run for the owner

**Covers:** FR-MERGEUPDATE-011, FR-MERGEUPDATE-012, FR-MERGEUPDATE-013, FR-MERGEUPDATE-017

## Actor

Factory; supervisor; owner.

## Preconditions

- A change already has 2 conflict resolutions in its state, possibly from earlier resumed or relaunched runs.
- At the `merge` stage the branch is behind and merging the base conflicts.

## Main flow

1. The factory finds the conflict and reads the count: 2.
2. The factory resolves nothing and commits nothing of that merge.
3. The run stops with `factory:needs-human`, reason `merge-conflict`.
4. The comment names each conflicting file and its causing base commits (short hash and subject).
5. The supervisor does not relaunch the stop; it waits for the owner.
6. The owner resolves the conflict by hand and relaunches the run.

## Alternative and error flows

- **A1, the update merges without conflict:** the count is not read as a stop; the update goes on (UC-MERGEUPDATE-001).

## Postconditions

- The count stays 2; nothing of the merge is committed.
- The owner knows which files and base commits caused the conflict.

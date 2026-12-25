# UC-MERGEUPDATE-010 Learn the merge update from the documentation

**Covers:** FR-MERGEUPDATE-017, FR-MERGEUPDATE-018

## Actor

Owner.

## Preconditions

- The owner saw a run stop at the `merge` stage, or wants to know what the factory does when the base moved after the change was ready.

## Main flow

1. The owner reads the `merge` stage row and gate of `core/docs/WORKFLOW.md` and learns that a behind branch is updated from the base, its conflicts resolved, and checked again before merging.
2. The owner reads the stops list and learns that `merge-conflict` also happens at the merge stage.
3. The owner reads the supervisor section and learns that `merge-conflict` is not relaunched.
4. The owner reads `docs/OPERATING.md` and learns what they still resolve by hand: a third conflict, a locked test changed by a side, a sensitive file, markers left, branch protection. A conflict is no longer a cause of `merge-failed`.
5. The owner reads the changelog entry: "A ready pull request whose base branch moved is updated from it, its conflicts resolved, and checked again before it is merged, instead of stopping as `merge-failed`."

## Alternative and error flows

- **A1, the owner gets a `merge-failed` stop:** the documentation tells them it is not a conflict, for example branch protection.

## Postconditions

- The owner knows when the factory merges alone and when it waits for them.

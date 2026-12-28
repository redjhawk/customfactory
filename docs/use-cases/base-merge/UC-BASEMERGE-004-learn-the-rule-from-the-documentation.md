# UC-BASEMERGE-004 Learn the rule from the documentation

**Covers:** FR-BASEMERGE-011

## Actor

Owner.

## Preconditions

- The owner saw a run stop with `merge-conflict`, or wants to know what the factory does when the base branch conflicts with a locked test file.

## Main flow

1. The owner reads `core/docs/WORKFLOW.md` and learns where the base branch is merged and that a conflict of additions only in a locked test file is resolved by keeping both sides, the change's lines first.
2. The owner reads the `merge-conflict` row of `docs/OPERATING.md` and learns that they are asked about a locked test file only when a side changed existing test lines.
3. The owner reads the changelog entry of the release that brought the behaviour: "A conflict in a locked test file where the change and the base branch only added lines is resolved by keeping both sides, instead of stopping the run."

## Alternative and error flows

- **A1, the owner is stopped by a `merge-conflict` on a locked test file:** the documentation tells them a side changed existing test lines, so the stop is expected.

## Postconditions

- The owner knows when the factory merges alone and when it asks them.

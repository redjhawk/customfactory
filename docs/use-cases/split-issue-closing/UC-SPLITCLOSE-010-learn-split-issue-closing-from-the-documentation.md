# UC-SPLITCLOSE-010 Learn how split issues close from the documentation

**Covers:** FR-SPLITCLOSE-015, FR-SPLITCLOSE-016, FR-SPLITCLOSE-017, FR-SPLITCLOSE-018, FR-SPLITCLOSE-019

## Actor

Owner of a monorepo project; maintainer.

## Preconditions

- The owner has a split issue and a component that stopped for the owner to merge.

## Main flow

1. The owner reads `docs/MONOREPOS.md`, *What a change does*: the split issue closes once every component is finished and one merged, also after a merge by hand; a component closed without a merge is listed as such; with none merged it waits for the owner; a reopened one stays open until it has a new sub-issue and all are finished.
2. The owner reads `docs/OPERATING.md`: they need not close the split issue after merging the last component. It lists the four summary lines and says what to do about `waiting for the owner`: close it by hand when the change is abandoned, or reopen or add a component sub-issue.
3. The owner looks up "split issue" in `docs/GLOSSARY.md`.
4. A maintainer reads the supervisor's rule in `core/docs/WORKFLOW.md`, *Supervisor and repair*.
5. The owner reads the release notes: the changelog fragment lists the fix, and the optional note says that split issues already stuck close on the first pass after the update.

## Alternative and error flows

- None.

## Postconditions

- The owner knows what to do, and what not to do, after merging the last component by hand.

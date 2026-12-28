# UC-SUPERSEDE-001 A newer release's update closes the outdated update pull requests

**Covers:** FR-SUPERSEDE-001, FR-SUPERSEDE-003, FR-SUPERSEDE-004, FR-SUPERSEDE-006, FR-SUPERSEDE-008

## Actor

Update workflow (run daily or by hand by the owner); the owner reads the result.

## Preconditions

- The project has the `factory-update` workflow installed, with `FACTORY_UPDATES` unset, `pr` or `auto`.
- The update pull requests of one or more older releases (for example v1.3.2 and v1.3.3) are open, each with only factory update commits, and their notices are open.
- A release newer than the installed one (v1.3.4) exists and its update pull request is not open yet.

## Main flow

1. The workflow runs for v1.3.4 and opens its branch, pull request and notice.
2. It lists the open update pull requests of older releases (numeric comparison: v1.3.9 is older than v1.3.10).
3. For each, it finds that every commit is a factory update commit.
4. It comments `Superseded by the update to v1.3.4: #<new PR>, #<new notice>` on the old pull request and closes it, without merging.
5. It does the same on the open notice of the same release.
6. The owner opens the pull requests list and sees only the v1.3.4 update; the branches `factory/update-v1.3.2` and `factory/update-v1.3.3` still exist.

## Alternative and error flows

- **A1, notice not open:** the old notice was closed by the owner or is missing. The pull request is closed and commented; no issue is closed.
- **A2, new pull request held or auto-merged:** with `FACTORY_UPDATES=auto` and the v1.3.4 update held for upgrade notes, or whatever the outcome of the automatic merge, the closing still happens.
- **A3, several outdated pull requests:** each is handled on its own; each pull request and notice receives one comment.

## Postconditions

- Each closed pull request and notice has exactly one "Superseded by" comment naming the new pull request and notice.
- No branch is deleted; the v1.3.4 pull request and notice are open.

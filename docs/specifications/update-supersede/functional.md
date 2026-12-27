# A newer release's update closes the outdated update pull requests

## Purpose

The owner sees only one factory update pull request at a time. When the `factory-update` workflow (`templates/github/workflows/factory-update.yml`) opens or refreshes the update pull request of a release, it closes the outdated update pull requests that hold only the factory's commit, together with their notices, so nobody merges an old version by mistake and no stale notice waits for an answer. Outdated pull requests that hold the owner's work stay open, and the new notice names them. Use case of #208 (issue #209).

## Actors

- **Owner**: the repository owner; reads, merges or closes the update pull requests and notices, and may push commits to an update branch.
- **Update workflow**: the `factory-update` workflow, run every day or by hand by the owner.

## Definitions

- **Update pull request**: an open pull request labelled `factory-update` whose head branch is `factory/update-<tag>`, `<tag>` a release tag; its release is `<tag>`.
- **Notice** (update notice): the open issue labelled `factory-update` titled `Agent factory <tag> is available`, the notice of release `<tag>`.
- **New release**: the release whose update pull request the current run opens or refreshes.
- **Outdated update pull request**: an update pull request whose release is older than the new release, comparing the three numbers of the release tag numerically (`v1.3.9` is older than `v1.3.10`).
- **Factory update commit**: a commit the update workflow made on an update branch, with the subject `chore(factory): update the agent factory to <tag>` of that branch's release.

## Scope

- The `factory-update` workflow every project installs: what it does with outdated update pull requests and their notices after it opens or refreshes the new release's pull request and notice, and what the new notice says about them.
- `core/docs/UPDATING.md`, the workflow's header comment and a `changelog.d/` fragment.

## Exclusions

- Deleting the branches of outdated updates: they are kept, so nothing is lost.
- Moving the owner's commits from an outdated pull request to the new one: the owner does it, as the notice says.
- The release schedule (`auto-release`) and the update schedule: unchanged.
- The handling of a declined release (a closed, unmerged pull request of the new release): unchanged.
- This repository's own `.github/workflows/factory-update.yml`: it receives the change through the update pull request of the release that contains it.

## Behaviour

### Success flows

- The run opens or refreshes the pull request and notice of vNEW while the update pull request of an older vOLD is open with only factory update commits → the vOLD pull request and the vOLD notice are closed, each after one comment `Superseded by the update to vNEW: #<new PR>, #<new notice>`; the branch `factory/update-vOLD` still exists.
- The same, but the vOLD pull request holds a commit that is not a factory update commit → the vOLD pull request and its notice stay open and get no comment; the vNEW notice contains the line `#<vOLD PR> holds your changes: carry them over to this branch or close it`.
- Several outdated update pull requests are open → each is handled on its own by the two rules above.
- An outdated update pull request whose notice is not open (closed by the owner, or missing) → the pull request is closed and commented as above; no issue is closed.
- The run refreshes vNEW's own pull request → that pull request and its notice are refreshed, never closed or commented as superseded.

### No-op flows

- The run opens no pull request (no release newer than the installed one, the new release was declined, or `FACTORY_UPDATES=off`) → no update pull request or notice is closed or commented.
- No outdated update pull request is open → nothing is closed or commented, and the new notice has no "holds your changes" line.

## Requirements

- **FR-SUPERSEDE-001**: When a run of the update workflow opens or refreshes the pull request of the new release, every outdated update pull request whose commits are all factory update commits is closed without being merged.
- **FR-SUPERSEDE-002**: An outdated update pull request with at least one commit that is not a factory update commit stays open.
- **FR-SUPERSEDE-003**: When an outdated update pull request is closed, the open notice of its release, if any, is closed too; when it stays open, its notice stays open.
- **FR-SUPERSEDE-004**: Each pull request and each notice closed by FR-SUPERSEDE-001/003 receives, before closing, exactly one comment `Superseded by the update to <new tag>: #<new PR>, #<new notice>`, with the new release's tag, pull request number and notice number. Pull requests and notices left open receive no comment.
- **FR-SUPERSEDE-005**: The new release's notice contains, for each outdated update pull request left open by FR-SUPERSEDE-002, one line `#<PR> holds your changes: carry them over to this branch or close it`; it contains no such line when none is left open. A later run that refreshes the notice rewrites these lines from the outdated pull requests open at that run.
- **FR-SUPERSEDE-006**: No branch is deleted by this behaviour, and the pull request and notice of the new release are never closed by it.
- **FR-SUPERSEDE-007**: Pull requests and issues that are not update pull requests or notices of an older release (another label, another branch name, a newer or equal release) are never closed or commented by it.
- **FR-SUPERSEDE-008**: The closing happens with `FACTORY_UPDATES` set to `pr` (or unset) or `auto`, whether or not the new pull request is held for a human, and whatever the outcome of an automatic merge.
- **FR-SUPERSEDE-009**: A run that opens or refreshes no update pull request closes and comments nothing.
- **FR-SUPERSEDE-010**: `core/docs/UPDATING.md`, section *Update through a pull request*, says that when the update opens a newer release's pull request it closes the older update pull requests that hold only its commit, with their notices and a "Superseded by" comment, keeps open those with the owner's commits and names them in the new notice, and never deletes branches; the header comment of `templates/github/workflows/factory-update.yml` says the same in one sentence; a `changelog.d/` fragment says: "The factory-update workflow closes the outdated update pull requests and their notices when it opens a newer release's, unless they hold your changes."

## Acceptance criteria

- Open: update PR to v1.3.3 (factory update commit only) and notice "Agent factory v1.3.3 is available"; the workflow runs for v1.3.4 → PR and notice of v1.3.4 open; PR and notice of v1.3.3 closed, each with the comment `Superseded by the update to v1.3.4: #<pr>, #<issue>`; branch `factory/update-v1.3.3` still exists.
- Open: update PR to v1.3.3 with an extra commit by the owner; the workflow runs for v1.3.4 → v1.3.3 PR and notice stay open, uncommented; the v1.3.4 notice contains `#<v1.3.3 PR> holds your changes: carry them over to this branch or close it`.
- Open: update PRs to v1.3.2 and v1.3.3, factory update commits only; the workflow runs for v1.3.4 → both closed with their notices, each commented once.
- Open: update PR to v1.3.9 (factory commit only); the workflow runs for v1.3.10 → the v1.3.9 PR is closed.
- The workflow runs again for v1.3.4 with its own PR open → that PR is refreshed, not closed or commented.
- `FACTORY_UPDATES=auto` and the v1.3.4 update held for upgrade notes → the v1.3.3 PR (factory commit only) and its notice are still closed.
- No release newer than the installed one → nothing is closed or commented.

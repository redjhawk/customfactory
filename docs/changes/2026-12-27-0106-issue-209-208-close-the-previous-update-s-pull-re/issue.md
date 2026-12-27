# Issue #209 [#208] Close the previous update's pull request when a newer release's opens

Part of #208

**Outcome**
The owner sees only one factory update pull request at a time: when a newer release's update opens, the outdated ones close themselves, so nobody merges an old version by mistake and no stale notice waits for an answer.

**Situation**
The `factory-update` workflow (installed from `templates/github/workflows/factory-update.yml`) opens, for each release newer than the installed version, a branch `factory/update-vX.Y.Z`, a pull request "Update the agent factory to vX.Y.Z" (label `factory-update`) and a notice issue "Agent factory vX.Y.Z is available" (label `factory-update`), which the pull request closes when it merges. It refreshes the pull request of the same release, but never looks at an older release's: when a release comes out while an older update pull request is still open (held for upgrade notes, files to merge by hand or failing checks, or simply not merged yet), both stay open. The newer pull request updates from the installed version to the newer release, so it already contains the older one. A pull request of a release closed without merging means today that the owner declined that release; closing an older release's pull request here does not change that, since the workflow only proposes the latest release.

Settled with the owner: an outdated pull request with only the factory's commit is closed together with its notice issue; one that holds commits the factory did not make (the owner's work on files to merge by hand or upgrade notes) is left open with its notice, and the new release's notice names it. Branches are never deleted.

**Visible behavior**
- The update opens or refreshes the pull request of vNEW while the update pull request of an older release vOLD is open with only the factory's commit → that pull request and the notice issue of vOLD are closed, each with a comment "Superseded by the update to vNEW: #<new PR>, #<new notice>"; its branch stays.
- The same, but the vOLD pull request holds commits the factory did not make → the vOLD pull request and its notice stay open; the vNEW notice says "#<old PR> holds your changes: carry them over to this branch or close it".
- The update opens no pull request (no newer release, or the latest release was declined) → no update pull request or notice is closed or commented.

**Decision rules**
1. An outdated update pull request is an open pull request with the `factory-update` label from a branch `factory/update-<tag>` whose release is older than the one the update is opening or refreshing.
2. An outdated pull request is closed only when every commit on it is the factory's update commit; any other commit keeps it open.
3. Closing an outdated pull request also closes the open notice issue of the same release; keeping it open keeps its notice open too.
4. Every closed pull request and notice gets one comment naming the new release's pull request and notice.
5. The new release's notice lists every outdated pull request kept open, each with the sentence of rule "holds your changes"; none when all were closed.
6. Branches are never deleted, and the pull request of the release being opened is never closed.
7. Closing happens with `FACTORY_UPDATES` set to `pr` or `auto`, whether or not the new pull request is held for a human.

**Acceptance examples**
- Open: update PR to v1.3.3 (factory commit only) with notice "Agent factory v1.3.3 is available"; the workflow runs for v1.3.4 → PR and notice of v1.3.4 open; PR and notice of v1.3.3 closed, each commenting "Superseded by the update to v1.3.4: #<pr>, #<issue>"; branch `factory/update-v1.3.3` still exists.
- Open: update PR to v1.3.3 with an extra commit by the owner; the workflow runs for v1.3.4 → v1.3.3 PR and notice stay open; the v1.3.4 notice says "#<v1.3.3 PR> holds your changes: carry them over to this branch or close it".
- Open: update PRs to v1.3.2 and v1.3.3, factory commits only; the workflow runs for v1.3.4 → both closed with their notices.
- The workflow runs again for v1.3.4 with its own PR open → that PR is refreshed, not closed.
- No release newer than the installed one → nothing is closed or commented.

**Feature path**
1. The owner leaves the update pull request of a release open.
2. A newer release comes out; the next `factory-update` run opens its pull request and notice.
3. The owner opens the pull requests list → only the newer update pull request is open (or, when they had pushed changes to the old one, both, with the new notice telling them to carry those changes over); the old one shows the "Superseded by" comment.

**Out of scope**
- Deleting the branches of outdated updates: kept, so nothing is lost.
- Moving the owner's commits from an outdated pull request to the new one: the owner does it, as the notice says.
- The release schedule (`auto-release`) and the update schedule: unchanged.

**Documentation**
- `core/docs/UPDATING.md`, section *Update through a pull request*: say that when the update opens a newer release's pull request it closes the older update pull requests that hold only its commit, with their notices and a "Superseded by" comment, keeps open those with the owner's commits and names them in the new notice, and never deletes branches.
- The header comment of `templates/github/workflows/factory-update.yml`: the same in one sentence.
- A `changelog.d/` fragment: "The factory-update workflow closes the outdated update pull requests and their notices when it opens a newer release's, unless they hold your changes."

**Depends on**
- nothing


## Comments by trusted authors


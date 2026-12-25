# Issue #182 [#181] Close a finished request in the release that contains its work

Part of #181

**Outcome**
The owner sees each request close on its own once every piece of its work has been merged and published in a release, with a comment and a milestone naming that version, so finished requests no longer stay open and the requests of a release can be listed from its milestone.

**Situation**
The factory's pull requests close the use case or technical task they build (`Closes #n`); nothing closes the request above them, and GitHub does not close a parent when its sub-issues close. A request's descendants are its use cases and, below them, the technical follow-ups the factory opens. In this repository a release is published after the merge (`auto-release.yml`: evaluations, then the tag `vX.Y.Z`), and can be skipped when evaluations fail; other projects may tag releases their own way, or never. The supervisor already runs whenever a run ends and about every 15 minutes. Settled with the owner: a request is finished when every descendant is closed, for any reason; it closes only once that work is in a published release; release notes are not changed. This replaces #126, closed as a duplicate.

**Visible behavior**
- An open request with at least one sub-issue, whose descendants (use cases and technical tasks, at any depth) are all closed, and whose merged pull requests are all contained in one published release tag, is closed by the supervisor with a comment `Released in vX.Y.Z`, listing each descendant with its pull request (or "closed without a pull request"), and gets the milestone `vX.Y.Z` (created if missing).
- While a descendant is open, or a merged pull request is in no published release yet, the request stays open and nothing is posted.
- In a repository with no release tag at all, the request closes once every descendant is closed, with a comment that lists them and says no release names it, and no milestone.
- The supervisor's summary lists each request it closed with its version, and each finished request waiting for a release.

**Decision rules**
1. Descendants are every sub-issue of the request, and the sub-issues of those, at any depth; closed as completed or as not planned both count as closed.
2. A request with no sub-issue is never closed by the factory.
3. The version is the earliest published release tag (a tag with a GitHub release, not a draft) that contains the merge commits of all the descendants' merged pull requests; a descendant closed without a merged pull request adds no constraint.
4. The comment and the milestone use the same version; a milestone that exists already is reused.
5. Requests that were already finished before this change are closed on the next supervisor pass by the same rules.
6. A request with `factory-hold` is closed by the same rules: the hold stops launches, not closing.
7. A request the owner reopens after it closed is closed again only when the rules hold again for a new descendant (no comment is posted twice for the same version).

**Acceptance examples**
- Request with use cases A and B, both merged, both in tag v1.3.0, the earliest release containing them → closed, comment `Released in v1.3.0` listing A and B with their PRs, milestone v1.3.0.
- Same, but B merged after the latest release → stays open; after v1.3.1 is published → closed in v1.3.1.
- Use case A merged in v1.3.0, technical task T under A still open → stays open.
- Use case A merged in v1.3.0, use case B closed as not planned → closed in v1.3.0, B listed as closed without a pull request.
- A repository with no tags, every descendant closed → closed with a comment that names no release, and no milestone.
- A request with no sub-issues → stays open.

**Feature path**
1. Close the last open descendant of a request whose other work is already released, merging its pull request and publishing a release that contains it → on the next supervisor pass, the request is closed, has the comment `Released in v<version>` with its descendants and pull requests, and the milestone `v<version>`.
2. Open Issues → Milestones → `v<version>` → the request is listed.
3. Read the supervisor run's summary → the request appears as closed in that version.

**Out of scope**
- Adding the requests to the release notes or to CHANGELOG.md (decided against for now; the milestone lists them).
- Closing use cases or technical tasks: their pull requests already do it.
- A state label or summary comment on open requests (#124, #125).

**Documentation**
- docs/OPERATING.md: in "Following a change", say that a request closes by itself once all its work is in a published release, with its version in a comment and a milestone, and how to list a release's requests from its milestone.
- core/docs/WORKFLOW.md, "Supervisor and repair": the supervisor closes finished requests by these rules, and its summary lists them.
- A new functional specification for closing requests (docs/specifications/), linked from docs/FUNCTIONAL_SPECIFICATIONS.md.
- CHANGELOG.md: a Changes entry in the next release.

**Depends on**
- nothing.


## Comments by trusted authors

### redjhawk at 2026-12-25T18:45:29Z

The `evals` check of PR #218 was re-run on the same commit and passes: the earlier failure was the agents not being able to run, not the change. Please continue with the merge.


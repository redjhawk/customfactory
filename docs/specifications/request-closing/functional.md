# Close a finished request in the release that contains its work

## Purpose

The factory's pull requests close the use case or technical task they build; nothing closes the request above them, and GitHub does not close a parent when its sub-issues close, so finished requests stay open. The owner wants each request to close on its own once all its work is merged and published in a release, with a comment and a milestone naming that version, so the requests of a release can be listed from its milestone. Use case of #181 (issue #182); replaces #126.

## Actors

- **Owner**: reads requests, their closing comments and milestones, the supervisor's summary; may reopen a closed request.
- **Supervisor**: on each pass (when a run ends and about every 15 minutes), checks every open request and closes the finished ones whose work is released.

## Definitions

- **Descendant**: a sub-issue of a request, or a sub-issue of a descendant, at any depth (use cases, and the technical tasks below them).
- **Finished request**: an open request with at least one descendant, all of whose descendants are closed, whether as completed or as not planned.
- **Pull requests of a descendant**: the merged pull requests linked to the descendant as closing it.
- **Published release**: a git tag that has a GitHub release which is not a draft (a prerelease counts).
- **Release of a request**: the earliest published release (by publication time) whose tag contains the merge commits of all the pull requests of all the request's descendants.
- **Closing comment**: the comment the supervisor posts on a request when it closes it.

## Scope

- Every open request (owner request or AI request), including those with `factory-hold` and those finished before this change.
- The supervisor's pass, its summary and `factory supervise --dry-run`.
- `docs/OPERATING.md`, `core/docs/WORKFLOW.md` and a changelog fragment.

## Exclusions

- Adding requests to the release notes or `CHANGELOG.md` (the milestone lists them).
- Closing use cases or technical tasks: their pull requests already do it.
- A state label or summary comment on open requests (#124, #125).
- Publishing or tagging releases.
- Requests already closed: never touched.

## Behaviour

### Success flows

- **Released**: a finished request, at least one of whose descendants has a pull request, and which has a release of a request `vX.Y.Z`: the supervisor posts the closing comment, sets the milestone `vX.Y.Z` on the request (creating the milestone when it does not exist, reusing it when it does) and closes the request. The comment's first line is `Released in vX.Y.Z`; below it, one line per descendant with its number and title, followed by its pull requests, or by `closed without a pull request` when it has none.
- **No release**: a finished request in a repository with no published release, or none of whose descendants has a pull request: the supervisor posts a closing comment that lists the descendants the same way and says that no release names it, sets no milestone and closes the request.
- **Waiting**: a finished request, with published releases in the repository and at least one pull request of a descendant contained in no published release: the request stays open, nothing is posted, and the summary lists it as waiting for a release. A later pass closes it in the first release published that contains all that work.
- **Not finished**: a request with an open descendant, or with no sub-issue: stays open, nothing is posted, no summary line about closing.
- **Reopened**: when the owner reopens a request the supervisor closed, the supervisor leaves it open while every one of its descendants is listed in its latest closing comment. Once it has a descendant not listed there, it is closed again by the same rules; when the version is the same as the one a closing comment already names, the supervisor closes it without posting a second comment.

### Summary

- The supervisor's summary has one line per request it closed in the pass: `#<n> closed, released in vX.Y.Z` or `#<n> closed, no release`.
- It has one line per finished request waiting for a release: `#<n> finished, waiting for a release`.

### Failure flows

- When the supervisor cannot read a request's descendants, their pull requests, the releases or whether a tag contains a commit, it leaves that request open and posts nothing in that pass; a later pass checks it again. Other requests are still checked.
- When posting the comment or setting the milestone fails, the request is not closed in that pass; a later pass completes it without posting a second comment for the same version.

## Requirements

- **FR-REQCLOSE-001**: On each pass, the supervisor checks every open request, owner request or AI request, including one labelled `factory-hold`; it never changes a closed request.
- **FR-REQCLOSE-002**: A request with no sub-issue is never closed by the factory.
- **FR-REQCLOSE-003**: A request with at least one open descendant, at any depth, stays open and receives no comment or milestone from the factory.
- **FR-REQCLOSE-004**: A descendant closed as completed and one closed as not planned both count as closed.
- **FR-REQCLOSE-005**: The version of a finished request is the earliest published release (a tag with a non-draft GitHub release, by publication time) whose tag contains the merge commit of every merged pull request linked as closing any descendant; a descendant without such a pull request adds no constraint.
- **FR-REQCLOSE-006**: A finished request with a version `vX.Y.Z` gets a comment whose first line is `Released in vX.Y.Z` and which lists every descendant with its number, title and pull requests, or `closed without a pull request`; it gets the milestone `vX.Y.Z`, created when missing and reused when it exists; then it is closed. The comment and the milestone name the same version.
- **FR-REQCLOSE-007**: A finished request in a repository with no published release, or none of whose descendants has a merged pull request, is closed with a comment that lists every descendant as in FR-REQCLOSE-006 and says that no release names it, and gets no milestone.
- **FR-REQCLOSE-008**: A finished request, in a repository with a published release, one of whose descendants' merged pull requests is contained in no published release, stays open and receives no comment or milestone; the next pass after a release containing all its work is published closes it in that release.
- **FR-REQCLOSE-009**: Requests already finished when this change ships are closed on the next supervisor pass by the same rules.
- **FR-REQCLOSE-010**: A request the owner reopened after the factory closed it is closed again only once it has a descendant not listed in its latest closing comment and FR-REQCLOSE-005 to 008 hold; the factory never posts two closing comments naming the same version (or two saying no release names it) on one request.
- **FR-REQCLOSE-011**: The supervisor's summary has a line `#<n> closed, released in vX.Y.Z` or `#<n> closed, no release` for each request it closed in the pass, and a line `#<n> finished, waiting for a release` for each finished request kept open by FR-REQCLOSE-008.
- **FR-REQCLOSE-012**: When any information needed to decide is unreadable, the request stays open with nothing posted in that pass, and the other requests are still checked; a closing interrupted after its comment is completed by a later pass without a second comment.
- **FR-REQCLOSE-013**: `factory supervise --dry-run` prints the same summary lines as a real pass and posts, creates, sets and closes nothing.
- **FR-REQCLOSE-014**: `docs/OPERATING.md`, section *Following a change*, says that a request closes by itself once all its work is in a published release, with its version in a comment and a milestone, and that a release's requests are listed from its milestone (Issues → Milestones → `vX.Y.Z`). `core/docs/WORKFLOW.md`, section *Supervisor and repair*, says the supervisor closes finished requests by these rules and its summary lists them. A `changelog.d/` fragment says: "The supervisor closes a request once all its work is merged and published in a release, with a `Released in vX.Y.Z` comment and the milestone of that version."

## Acceptance criteria

- Request with use cases A and B, both merged, both in v1.3.0, the earliest release containing them → closed; comment `Released in v1.3.0` listing A and B with their pull requests; milestone v1.3.0; summary `#<n> closed, released in v1.3.0`.
- Same, but B merged after the latest release → stays open, nothing posted, summary `#<n> finished, waiting for a release`; after v1.3.1 is published → closed in v1.3.1.
- Use case A merged in v1.3.0, technical task T under A still open → stays open, nothing posted.
- Use case A merged in v1.3.0, use case B closed as not planned → closed in v1.3.0, B listed as `closed without a pull request`.
- Repository with no published release, every descendant closed → closed with a comment that names no release, no milestone; summary `#<n> closed, no release`.
- Request with no sub-issue → stays open.
- Milestone v1.3.0 exists already → reused, no second milestone.
- Request labelled `factory-hold`, finished and released in v1.3.0 → closed in v1.3.0.
- v1.3.0 is a draft release, v1.3.1 published and contains the work → closed in v1.3.1.
- Owner reopens a request closed in v1.3.0, no new descendant → stays open on every pass, nothing posted; a new use case C is added, merged and released in v1.4.0 → closed in v1.4.0 with a new comment.
- `factory supervise --dry-run` with a finished, released request → prints `#<n> closed, released in vX.Y.Z`; the request stays open, with no comment or milestone.

# Request closing: technical specification

Functional specification: [functional.md](functional.md). Issue #182 (part of #181). Test cases: `docs/changes/2026-12-24-1008-issue-182-181-close-a-finished-request-in-the-rel/testcases.md`.

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. See Design.
- **Bash scripts (`core/bin`, `install.sh`, `tools`)**: not affected. `factory supervise` already passes `--dry-run` through.
- **Workflow templates (`templates/`)**: affected, one line: `templates/github/workflows/factory-supervisor.yml`, the `actions/checkout` step gets `fetch-depth: 0`, so every tag and merge commit is in the checkout for the containment check. Installed repositories get it with their next template update (manual follow-up below); until then a shallow checkout makes the check fail, and the request stays open (FR-REQCLOSE-012).
- **Prompts, skills, evals**: not affected. No stage agent reads or writes requests' closing.
- **Persistence, migrations, API contract, components**: not affected. The supervisor keeps no data between passes: the state is the request's own comments, milestone and open/closed state on GitHub. One component, no contract file (the GitHub API is an external boundary). Closing a request is undone by reopening it (FR-REQCLOSE-010 covers it); nothing is deleted.
- **Documentation**: `docs/OPERATING.md`, `core/docs/WORKFLOW.md`, `changelog.d/182.md`.

## Design

Pure functions are exported from `core/bin/supervisor.mjs`; the reading and writing functions are the side effects at the bottom of the file, and `main()` only calls them and prints. Everything is read through `gh` and `git` in the current directory (the repository checkout).

### Pure functions

- `descendantsDone(descendants)`: `true` when the list is not empty and every entry has `state: 'CLOSED'` (any close reason). FR-REQCLOSE-002, 003, 004.
- `releaseOf(prs, releases, contains)`: `prs` is the list of merge commit SHAs of every merged pull request of every descendant; `releases` is `[{ tag, publishedAt }]` of the published releases; `contains(tag, sha)` is `true`/`false`. Returns `{ tag }` for the earliest by `publishedAt` (then by tag name) among the releases that contain every SHA, when `prs` is not empty; `{ tag: null, waiting: true }` when `prs` is not empty, `releases` is not empty and none contains all the SHAs; `{ tag: null }` (no release) when `releases` is empty or `prs` is empty. With `prs` not empty and `releases` empty the result is `{ tag: null }` too (FR-REQCLOSE-007). FR-REQCLOSE-005, 007, 008.
- `closingComment(version, descendants)`: the body. First line `Released in vX.Y.Z` (the tag as it is, `v` included in the tag name), or `Closed: no release names this request.` for `version` null; then a blank line, one line per descendant by number: `- #<n> <title>: #<pr>, #<pr>` or `- #<n> <title>: closed without a pull request`. The body ends with the hidden marker `<!-- factory-closed {"version":"v1.3.0","descendants":[11,12]} -->` (`"version":null` for no release). `FACTORY_MARKER` is added as well. FR-REQCLOSE-006, 007.
- `closingMarker(comments, trusted)`: the marker of the latest comment of a trusted author that carries `factory-closed`, or `null`; comments of other authors never count (TC-021). Same style as `marker`/`classify`: a `CLOSED_RE` next to `STOP_RE`. FR-REQCLOSE-010.
- `closePlan(request, descendants, comments, release, trusted)`: the decision for one finished request, returning `{ action: 'wait' | 'skip' | 'close', version, comment: bool }`:
  - latest closing marker `m` of the request: when `m` exists and the request has no descendant outside `m.descendants` → `skip` (the owner reopened it, nothing new; FR-REQCLOSE-010). Checked first, so a reopened request gets no waiting line either (FR-REQCLOSE-011). A request closed without any factory comment (never) has no marker and is closed by the rules (FR-REQCLOSE-009).
  - `release.waiting` → `wait` (summary line, nothing written).
  - otherwise `close`, with `comment: false` when any trusted closing marker of the request already has the same `version` (null equals null), whatever descendants it lists (a completion of an interrupted closing, or the same version again after a reopen with a new descendant: never two comments naming one version, FR-REQCLOSE-010, 012, TC-020); else `comment: true`.
  
  A closing interrupted after its comment leaves an open request whose marker covers all descendants, which looks like a reopen. The two differ by a `closed` event after the marker's comment, so `closePlan` takes `closedAfter: boolean` (read by `closedAfter`, below). `skip` needs `closedAfter` true. With `closedAfter` false and a covering marker of the same version the plan is `close` with `comment: false` (completing the closing); with a different version it is `close` with `comment: true` (the work moved to a later release meanwhile).

### Reading (side effects)

All reads throw on a `gh` or `git` failure; `checkRequest` catches per request and returns `{ unreadable: reason }`, which leaves the request open with nothing posted and no summary line other than `#<n> not checked, <reason>` (FR-REQCLOSE-012; a line for a failure is allowed, the functional spec only fixes the lines of closed and waiting requests).

- Open requests: from `open` (`openIssues`, already read): issues with `REQUEST_LABEL` or `AI_REQUEST_LABEL`. A closed request is never in the list, so it is never changed (FR-REQCLOSE-001). `factory-hold` does not exclude (FR-REQCLOSE-001). The 200-issue limit of `openIssues` applies as for the queue.
- Lists (sub-issues, releases, events, milestones) are read page by page (`allPages`: `per_page=100&page=<n>` until a page has fewer than 100 items), as `comments` does, rather than with `--paginate`, whose output is several JSON arrays.
- Sub-issues: `gh api repos/<repo>/issues/<n>/sub_issues`, the fields `number`, `title`, `state` (`open`/`closed`, upper-cased).
- `descendantsOf(repo, request)`: depth-first over `subIssues`, a `Set` of visited numbers guards a cycle; returns `[{ number, title, state }]` without duplicates. A request with no sub-issue gives `[]` and `descendantsDone` is false (FR-REQCLOSE-002). Closed descendants are walked too: a closed use case may have an open task.
- `pullRequestsOf(repo, number)`: `gh api graphql` with `-f query=<q> -F owner=<o> -F name=<r> -F number=<n>`; the query reads `repository.issue.closedByPullRequestsReferences(includeClosedPrs: true, first: 50) { nodes { number merged mergeCommit { oid } } }`. Keeps the nodes with `merged: true`; a merged node without `mergeCommit.oid` is an unreadable input. Only finished requests are read this far (after `descendantsDone`), so an unfinished request costs only the sub-issue reads.
- `publishedReleases(repo)`: `gh api repos/<repo>/releases`, keeps `draft: false` (a prerelease counts), `{ tag: tag_name, publishedAt: published_at }`. A tag with no GitHub release is not in the list, hence ignored (TC-010). Read once per pass, only when the first finished request is found.
- `tagContains(tag, sha)`: `git merge-base --is-ancestor <sha> refs/tags/<tag>` run with `spawnSync` in the current directory; exit 0 is `true`, exit 1 is `false`, any other exit (unknown tag or commit, shallow repository) throws (TC-022). Real ancestry, not dates (TC-012).
- `requestComments(repo, n)`: the existing `comments(repo, n)`, read for a finished request only.
- `closedAfter(repo, n, markerAt)`: `gh api repos/<repo>/issues/<n>/events?per_page=100 --paginate`; `true` when an event `closed` has `created_at` at or after `markerAt` (the closing comment's `createdAt`). GitHub times go down to the second and the close follows the comment within it, so the comparison is `>=`; a close before the comment cannot share its second, since the comment is posted on an open request. Read only when a covering marker exists.

### Writing (skipped under `--dry-run`)

In this order for one request, each a `gh` call; the first failure stops this request (it is caught per request, the pass goes on) and a later pass resumes (FR-REQCLOSE-012):

1. Comment, when `plan.comment`: `gh issue comment <n> -R <repo> --body-file -`.
2. Milestone, when the version is not null: `ensureMilestone(repo, version)`: `gh api repos/<repo>/milestones?state=all --paginate` and a title match reuses it, else `gh api repos/<repo>/milestones -f title=<version>` creates it; then `gh api repos/<repo>/issues/<n> -X PATCH -F milestone=<number>`. Setting a milestone already set is a no-op (idempotent). Milestone creation and setting happen after the comment, so a failure there leaves "one comment, no milestone" and the next pass, finding the covering marker with `closedAfter` false, repeats the milestone and the close without a comment (TC-024).
3. Close: `gh issue close <n> -R <repo>`; a request that is already closed by then is no error worth stopping for beyond the `gh` message.

A failure at the comment leaves nothing posted: the next pass posts it. A failure at the close leaves comment and milestone: the next pass only closes.

### Summary lines

`closeLines(results)`: for each request by number, `#<n> closed, released in <tag>`, `#<n> closed, no release`, `#<n> finished, waiting for a release`, or `#<n> not checked, <reason>` for an unreadable one (FR-REQCLOSE-011). `skip` and not finished requests give no line (TC-004, 005, 027). The lines are the same in `--dry-run`: the pass computes the plan and prints the lines of what it would do, writing nothing (FR-REQCLOSE-013; TC-025, 026). A request whose write failed prints `#<n> not closed, <reason>`, not a `closed` line.

### `main()` flow

`closeFinishedRequests(repo, open, trusted, dryRun)` runs after `decisions` are applied and before the summary is printed; it does not depend on a free place in the queue, on the probe or on `claude`. It runs on every pass, including one with no free place (FR-REQCLOSE-009). Its lines are appended to the summary after the `note` lines. The run works on the data of one pass; passes are serialized by the workflow's concurrency group, so there is no shared state. A failure of the whole function (not of one request) is caught in `main()`, printed as `requests: not checked, <reason>`, and does not stop the supervisor's other duties.

### Errors, concurrency, compatibility

- Unreadable input (sub-issues, pull requests, releases, `git`): the request stays open, nothing posted, other requests checked; the next pass retries.
- Two comments for one version cannot occur: the marker check precedes the comment, and the posting is last-write-once within a serialized pass. A crash between the comment and its visibility is the only window; the next pass reads the comment.
- Compatibility: new behaviour for every repository that has requests; a request finished long ago is closed on the first pass (FR-REQCLOSE-009), a one-time burst with one comment each. The owner reopens one to keep it open; the reopened request is left open while no new descendant exists.
- Hard to undo: none. Closing a request is reversible by reopening; a milestone and comment are not deleted by the factory.

## Refactoring

None. `comments` and `openIssues` are reused unchanged.

## Files to change

- `core/bin/supervisor.mjs`: `CLOSED_RE`, `descendantsDone`, `releaseOf`, `closingComment`, `closingMarker`, `closePlan`, `closeLines`, the readers and writers above, `closeFinishedRequests`, the call in `main()` and the header comment.
- `templates/github/workflows/factory-supervisor.yml`: `fetch-depth: 0` on `actions/checkout`.
- `core/docs/WORKFLOW.md`: *Supervisor and repair* (FR-REQCLOSE-014).
- `docs/OPERATING.md`: *Following a change* (FR-REQCLOSE-014).
- `changelog.d/182.md`: `Step: minor`, section `### Changes`, the entry sentence of FR-REQCLOSE-014 exactly.
- `tests/supervisor.test.mjs`: unit tests TC-007, TC-011, TC-021.
- `tests/supervisor-request-closing.test.sh` (new): integration and doc tests.

## Test files per test case

Integration tests run `node core/bin/supervisor.mjs` (one pass; `--dry-run` for the dry run; TC-025 may use `factory supervise --dry-run`) in a temporary real git repository with real tags and merge commits, with `GITHUB_REPOSITORY=o/r`, `FACTORY_TRUSTED_ACTORS=owner`, `FACTORY_MAX_ACTIVE=0` and a fake `gh` on `PATH`. The fake `gh` answers from a fixture directory and logs every call; it serves: `run list`, `issue list` (open issues with labels), `api repos/o/r/issues/N/sub_issues`, `.../comments`, `.../events`, `api graphql` (the `closedByPullRequestsReferences` query, number read from `-F number=`), `api repos/o/r/releases`, `api repos/o/r/milestones` (GET and POST), `api repos/o/r/issues/N` PATCH; writes: `issue comment`, `issue close`. It fails a call listed as failing in the scenario (TC-022 to 024) and records every write so dry-run tests assert none. The other reads of a pass (`/parent`, `dependencies`, `jobs`) answer empty, as in `tests/supervisor-priority.test.sh`.

| TC | File |
|---|---|
| TC-007, TC-011, TC-021 | `tests/supervisor.test.mjs` (unit, node --test) |
| TC-001 to TC-006, TC-008 to TC-010, TC-012 to TC-020, TC-022 to TC-027 | `tests/supervisor-request-closing.test.sh` (integration) |
| TC-028, TC-029, TC-030 | `tests/supervisor-request-closing.test.sh` (doc checks with `grep`, TC-030 on `changelog.d/*.md`) |

## Technical IDs

- **TS-REQCLOSE-001** (`descendantsOf`, `descendantsDone`, request without sub-issue, hold and closed requests): FR-REQCLOSE-001, 002, 003, 004.
- **TS-REQCLOSE-002** (`pullRequestsOf`, `publishedReleases`, `contains`, `releaseOf`): FR-REQCLOSE-005, 007, 008.
- **TS-REQCLOSE-003** (`closingComment`, `ensureMilestone`, write order and idempotence): FR-REQCLOSE-006, 007, 012.
- **TS-REQCLOSE-004** (`closingMarker`, `closePlan`, `closedAfter`: reopen and no second comment): FR-REQCLOSE-009, 010.
- **TS-REQCLOSE-005** (`closeLines`, dry run, per-request failure handling in `closeFinishedRequests`): FR-REQCLOSE-011, 012, 013.
- **TS-REQCLOSE-006** (documentation, changelog fragment, template `fetch-depth`): FR-REQCLOSE-014.

## Manual follow-ups

- Repositories that already installed the factory need `fetch-depth: 0` on the checkout of their `.github/workflows/factory-supervisor.yml` (a template update copies it); without it, requests whose commits are not in the shallow checkout stay open and the summary shows `not checked`.
- The first pass after the upgrade closes every request already finished and released, one comment each; say so in the release notes.

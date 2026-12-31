# Split issue closing: technical specification

Functional specification: [functional.md](functional.md). Issue #290 (part of #288). Test cases: `docs/changes/2026-12-31-1349-issue-290-288-close-a-split-issue-once-its-compon/testcases.md`.

## Tiers

- **Supervisor (`core/bin/supervisor.mjs`)**: affected. It holds the one implementation of the closing rule (pure decision, reads, writes), used by its pass and by the run (see Design).
- **Bash scripts (`core/bin/factory.sh`)**: affected. `close_split_parent` no longer decides; it calls the supervisor's `--close-split <parent>` mode. `factory supervise --dry-run` already passes `--dry-run` through.
- **Workflow templates, prompts, skills, evals**: not affected. No stage agent reads or writes the closing; the supervisor workflow's checkout and permissions are the ones request closing already needs (it reads and closes issues).
- **Persistence, migrations, API contract, components**: not affected. The supervisor keeps no data between passes: the state is the split issue's comments and open/closed state on GitHub. One component, no contract file. Closing is undone by reopening (FR-SPLITCLOSE-007 covers it); nothing is deleted.
- **Documentation**: `docs/MONOREPOS.md`, `docs/OPERATING.md`, `core/docs/WORKFLOW.md`, `docs/GLOSSARY.md`, `changelog.d/290.md`.

## Design

### What identifies a split issue

An open issue carrying the stage label `factory:split` (set by `stage_split` through `set_stage_label split`). Requests and use cases never get it (FR-SPLITCLOSE-001). The label is read from the already listed open issues (`openIssues`), so `factory-hold` does not exclude and closed issues never appear. The 200-issue limit of `openIssues` applies as for requests.

### Pure functions (exported, `core/bin/supervisor.mjs`)

- `classifyComponents(components)`: `components` is `[{ number, title, state, createdAt, pulls: [prNumber] }]` (`pulls` are the merged pull requests linked as closing it). Returns `{ open: bool, finished: bool, merged: k, total: n }`; a component is finished when `state` is `CLOSED` whatever the reason, merged when `pulls` is not empty. A component with no pull request, with only unmerged ones, or only mentioned ones is finished and not merged (TC-006). FR-SPLITCLOSE-002.
- `splitClosingComment(components)`: components sorted by number. First line `Every component of this change is merged.` when every component is merged, else `Every component of this change is finished; <k> of <n> merged.`; a blank line; one line per component `#<n> <title>, merged in #<pr>[, #<pr>]` or `#<n> <title>, closed without a merge`; then `FACTORY_MARKER` and the hidden marker `<!-- factory-split-closed {"components":[11,12,13]} -->` (the numbers of all components listed). FR-SPLITCLOSE-005; TC-001, 002, 022.
- `splitClosingMarkers(comments, trusted)`: the split closing comments of trusted authors (comments of others never count), each `{ at, components: [numbers] | null, legacy: bool }`. A new comment is read by `SPLIT_CLOSED_RE = /<!-- factory-split-closed (\{.*?\}) -->/`. A comment of an earlier version, matching `/Every component of this change is merged; the last one was #\d+\./`, is `{ legacy: true, components: null }` and lists every component created at or before its `at`. The latest one by time decides (TC-011, 012). FR-SPLITCLOSE-007.
- `splitPlan(components, markers, closedAfterLatest)`: `{ action: 'none' | 'keep-open' | 'skip' | 'close', comment: bool }`, in this order:
  1. a component is open → `none` (FR-SPLITCLOSE-006);
  2. none merged → `keep-open` (summary line on every pass, nothing written; FR-SPLITCLOSE-008);
  3. a latest marker `m` exists and every component is listed by it (by number, or by `createdAt <= m.at` for a legacy one): with `closedAfterLatest` true → `skip` (the owner reopened it, FR-SPLITCLOSE-007); with `closedAfterLatest` false → `close` with `comment: false` (an interrupted closing is completed, FR-SPLITCLOSE-011);
  4. otherwise `close` with `comment: true` (also when no marker exists: a split issue that was stuck before the update, FR-SPLITCLOSE-012, or a reopened one with a new component).

  The reopen/interrupted distinction is the one of request closing: `closedAfter(repo, n, m.at)` (existing function, an event `closed` at or after the marker's comment). It is read only when a latest marker lists every component. Rule 2 before rule 3 means a reopened issue whose components were all closed without a merge shows the waiting line, which is correct: nothing is listed as merged.
- `splitLines(results)`: by issue number, `#<n> split issue closed, <k> of <m> components merged`, `#<n> split issue kept open, no component merged, waiting for the owner`, `#<n> split issue not checked, <reason>`, `#<n> split issue not closed, <reason>`. `none` and `skip` give no line. TC-021; FR-SPLITCLOSE-008 to 011.

### Reading (side effects)

All reads throw on a `gh` failure; the check of one split issue catches it and returns `{ unreadable: reason }`: the issue stays open, nothing is posted, the other split issues are still checked (FR-SPLITCLOSE-010).

- Components: `allPages(repos/<repo>/issues/<n>/sub_issues)`, direct sub-issues only (no walk down: the sub-issues of a component are its own business). Fields `number`, `title`, `state`, `created_at`.
- Pull requests: the existing `pullRequestsOf(repo, number)`, read only when every component is closed (an open component ends the check at once, so an unfinished split issue costs one read).
- Comments: the existing `comments(repo, n)`, read when every component is finished and at least one merged.
- `closedAfter`: as above.
- A failure reading any of the four sources gives `not checked` (TC-015, four sub-cases).

### Writing (skipped under `--dry-run`)

For one split issue, each a `gh` call, the first failure stops this issue and a later pass resumes:

1. Comment, when `plan.comment`: `gh issue comment <n> -R <repo> --body-file -` with `splitClosingComment`. Failure → `not closed` (TC-017).
2. Close: `gh issue close <n> -R <repo>`. Failure → `not closed`; the comment stays and the next pass sees a marker that lists every component with no `closed` event after it, so it only closes (TC-016, 018).

No milestone, no wait for a release (FR-SPLITCLOSE-003).

### The pass and the run share one function

`closeSplitIssue(repo, number, trusted, dryRun)` does read, plan and write for one split issue and returns a result. It is used by:

- `closeFinishedSplitIssues(repo, open, trusted, dryRun)`: for every open issue with the label `factory:split`; failures per issue, as in `closeFinishedRequests`. Its lines are appended to the summary after the request lines. It runs on every pass, with or without a free place, before the waiting-issue planning could rely on it only in later passes: the closing happens in the same pass as the others, and an issue stopped with `waiting-issue` on the split issue resumes through the existing `decide`/`planEndedWaits` rules, which read the split issue's state (FR-SPLITCLOSE-013; no change to those rules, TC-019 verifies it). A failure of the whole function is caught in `main()` and printed as `split issues: not checked, <reason>`, without stopping the supervisor's other duties.
- `node core/bin/supervisor.mjs --close-split <parent>`: runs `closeSplitIssue` for that one issue and exits 0 whatever the result, printing the result line to stderr. `close_split_parent` in `core/bin/factory.sh` calls it after the merged-comment (`FACTORY_SUPERVISOR` path as `factory supervise` resolves it) and only logs a failure, so the run keeps its normal outcome (FR-SPLITCLOSE-004; TC-003, 005, 018). The run's check already sees its own component as closed or not: the merged pull request closes the sub-issue as GitHub processes the merge, which may lag by seconds. Hence `closeSplitIssue` run by the run treats a component whose number equals the new `--component <n>` argument (the run's issue) as closed, with the pull request passed by `--pr <p>` as its merged pull request when `pullRequestsOf` does not yet list it. If the lag is wrong either way, the supervisor's next pass corrects it: the plan is the same, and the comment is never posted twice because of the marker rule (FR-SPLITCLOSE-011).

Both paths fail without a second comment: the marker is part of the comment, and the plan reads it before posting. Passes are serialized by the workflow's concurrency group; a run and a pass can overlap, and the window is one comment posted between a read and a post, which the next read corrects only by never adding a second comment as the marker lists the same components (accepted, as in request closing).

### Dry run

`--dry-run` computes the plan and prints the same lines, writing nothing (FR-SPLITCLOSE-014; TC-020).

### Errors, concurrency, compatibility

- Unreadable input: stays open, nothing posted, retried next pass.
- Compatibility: the comment of the old run (`...; the last one was #<n>.`) stays valid as a marker (legacy). New behaviour for every project with split issues; those finished before the update close on the first pass (FR-SPLITCLOSE-012), one comment each, in a one-time burst.
- Hard to undo: none. Reopening undoes the closing.

## Refactoring

None. `allPages`, `comments`, `pullRequestsOf`, `closedAfter`, `firstLine` and `gh` are reused unchanged.

## Files to change

- `core/bin/supervisor.mjs`: `classifyComponents`, `splitClosingComment`, `splitClosingMarkers`, `splitPlan`, `splitLines`, `closeSplitIssue`, `closeFinishedSplitIssues`, the `--close-split` mode with `--component` and `--pr`, the call in `main()`, the header comment.
- `core/bin/factory.sh`: `close_split_parent` (calls the supervisor; keeps its early return when `split_parent` is empty; no more `sub_issues` check or comment of its own).
- `core/docs/WORKFLOW.md`: *Supervisor and repair* (FR-SPLITCLOSE-017).
- `docs/MONOREPOS.md`: *What a change does* (FR-SPLITCLOSE-015).
- `docs/OPERATING.md` (FR-SPLITCLOSE-016).
- `docs/GLOSSARY.md`: "split issue" (FR-SPLITCLOSE-018).
- `changelog.d/290.md`: a fix, the sentence of FR-SPLITCLOSE-019, and `### Optional notes` (check the format against the other fragments and `docs/RELEASING.md`).
- `tests/supervisor.test.mjs`: unit tests.
- `tests/supervisor-split-closing.test.sh` (new): integration and documentation tests.

## Test files per test case

Integration tests run `node core/bin/supervisor.mjs` (one pass; `--dry-run`; `--close-split` for the run path, and `factory supervise --dry-run` for TC-020) in a temporary git repository, with `GITHUB_REPOSITORY=o/r`, `FACTORY_TRUSTED_ACTORS=owner`, `FACTORY_MAX_ACTIVE=0` and a fake `gh` on `PATH`, built as in `tests/supervisor-request-closing.test.sh`. It serves `issue list` with labels, `sub_issues`, `comments`, `events`, `api graphql` (`closedByPullRequestsReferences`), `issue view` and `issues/N` state, and logs the writes `issue comment` and `issue close`; the scenario can make one call fail. TC-003, 005 and 018 run the run's closing through `--close-split` as `close_split_parent` calls it.

| TC | File |
|---|---|
| TC-002, TC-006, TC-021, TC-022 | `tests/supervisor.test.mjs` (unit, node --test) |
| TC-001, 003 to 005, 007 to 020 | `tests/supervisor-split-closing.test.sh` (integration) |
| TC-023 to TC-027 | `tests/supervisor-split-closing.test.sh` (documentation checks with `grep`; TC-027 on `changelog.d/*.md`, running the changelog checks the repository has) |

## Technical IDs

- **TS-SPLITCLOSE-001** (split issue identification, hold, closed and non-split issues, `closeFinishedSplitIssues`): FR-SPLITCLOSE-001, 006.
- **TS-SPLITCLOSE-002** (`classifyComponents`, readers of components and pull requests): FR-SPLITCLOSE-002, 003.
- **TS-SPLITCLOSE-003** (`splitClosingComment`, first line, order): FR-SPLITCLOSE-005.
- **TS-SPLITCLOSE-004** (`splitClosingMarkers`, `splitPlan`, `closedAfter`: reopen, legacy comment, no second comment, first pass after the update): FR-SPLITCLOSE-007, 008, 011, 012.
- **TS-SPLITCLOSE-005** (`splitLines`, per-issue failure handling, `--dry-run`): FR-SPLITCLOSE-009, 010, 014.
- **TS-SPLITCLOSE-006** (`--close-split`, `close_split_parent` in the run): FR-SPLITCLOSE-004, 011.
- **TS-SPLITCLOSE-007** (waiting issues resume through the unchanged rules): FR-SPLITCLOSE-013.
- **TS-SPLITCLOSE-008** (documentation and changelog fragment): FR-SPLITCLOSE-015 to 019.

## Manual follow-ups

None. The first pass after the update closes every split issue already finished and not closed, one comment each; the changelog's optional note says so.

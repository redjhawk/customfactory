# A newer release's update closes the outdated update pull requests: technical specification

Functional specification: [functional.md](functional.md). Issue #209 (part of #208). Change folder test cases: `TC-001`..`TC-020`.

## Tiers

- **Workflow template (`templates/github/workflows/factory-update.yml`)**: affected (Design 1 to 4). The only code change.
- **Bash scripts (`core/bin`), supervisor, prompts, skills, evals, `install.sh`**: not affected; `factory update` is not changed, the closing lives in the workflow's Update step.
- **This repository's own `.github/workflows/factory-update.yml`**: not touched (code stages cannot edit it); it receives the change through the update pull request of the release containing this change. Manual follow-up: none.
- **Persistence, migrations, API contract, components**: not affected. One component, no contract file, nothing hard to undo (branches are never deleted, closed pull requests can be reopened), no refactoring. Persistence is GitHub itself: pull requests, issues, comments.
- **Documentation**: `core/docs/UPDATING.md`, the workflow header comment, a changelog fragment.

## Design

All changes are in the Update step's `run:` block. Values come from `env:` (`TAG`, `BASE`, `FACTORY_UPDATES`, `RUNNER_TEMP`, `GITHUB_OUTPUT`), never from `${{ }}` in the script (rule of #149, checked by `tests/update-ref.test.sh`). No new `env:` entry is needed; `GH_TOKEN` is the job's.

The step stays one script, in this order, so the new numbers exist when comments are written and the held lines are in the notice when it is written:

1. Unchanged: declined check (exit 0 before anything is closed: FR-009), branch, `factory update`, commit, push, label, `hold`.
2. **Find the outdated pull requests** (new, before the notice is written):
   - `gh pr list --label factory-update --state open --json number,headRefName` (limit raised with `--limit 100`).
   - Keep entries whose `headRefName` matches `^factory/update-(v[0-9]+\.[0-9]+\.[0-9]+)$` (explicit `[0-9]`, bash `[[ =~ ]]`; anything else, such as `feature/update-v1.3.3`, is ignored: FR-007), take the tag, and keep it only when it is strictly older than `$TAG`. Compare the three numbers numerically: split on `.` after removing `v` and compare major, then minor, then patch with `(( ))`, or `sort -V` on the two tags and test the older is not equal. A newer or equal tag is never touched, so the new release's own pull request is never closed (FR-006).
   - For each outdated one, read its commit subjects: `gh pr view <n> --json commits -q '.commits[].messageHeadline'`. The pull request is *factory-only* when there is at least one subject and every subject equals exactly `chore(factory): update the agent factory to <old tag>` (a fixed-string comparison with `=`, not a pattern; a merge commit or a subject for another tag is the owner's). Output that cannot be read (command failure) keeps the pull request open, the safe side.
   - Two bash arrays result: `close_prs` (factory-only: number and tag) and `kept_prs` (numbers).
3. **Notice** (existing code): after `plan`, append to the notice text one line per kept pull request, `#<n> holds your changes: carry them over to this branch or close it`, in a block after `plan` (before the summary) in `notice.md`. The notice is rewritten on each run (`gh issue edit --body-file` or create), so a later run rewrites the lines from the pull requests open then (FR-005, TC-007) and never duplicates one. No line when `kept_prs` is empty (TC-010). The pull request body (`summary.md`) gets no such line.
4. Create or edit the notice, create or refresh the pull request, `pr` and `issue` known. A newly created pull request's number comes from the URL `gh pr create` prints (`grep -oE '[0-9]+$'`, as for the notice), with `gh pr list --head` as the fallback, since the list can lag behind the create.
5. **Close** (new, after `pr` and `issue` are known, before `echo ... >>GITHUB_OUTPUT`; the closing does not depend on `FACTORY_UPDATES`, on `hold` or on the Merge step, which runs afterwards: FR-008, TC-013/014). When `pr` or `issue` is still empty, nothing is closed (the comment must name both: FR-004) and the step prints a `::warning::`.
   For each `close_prs` entry `(n, oldtag)`:
   For each `close_prs` entry `(n, oldtag)`:
   - `msg="Superseded by the update to $TAG: #$pr, #$issue"`.
   - Find its open notice: `gh issue list --label factory-update --state open --search "\"Agent factory $oldtag is available\" in:title" --json number,title -q '.[] | select(.title == "Agent factory <oldtag> is available") | .number'`. The title is compared exactly, in `jq` through `--arg`/`env`-free form: pass the title with `jq`'s `$title` via `--jq` is not available in `gh`, so the script selects by `[ "$t" = "$title_old" ]` in bash over `-q '.[] | "\(.number)\t\(.title)"'` lines (a title of another text or a number not matching is ignored: TC-011). The first match is the notice; none means no issue is touched (TC-008).
   - `gh pr comment "$n" --body "$msg"`, then `gh pr close "$n"` (no `--delete-branch`: FR-006, TC-015). Then, when a notice number was found, `gh issue comment "$notice" --body "$msg"` and `gh issue close "$notice"`. The comment precedes the close for each (FR-004, TC-001).
   - A failure of one close or comment does not stop the others: `|| echo "::warning::could not close #$n"` for each call. The step then still publishes `pr` and `issue`, so the Merge step is unaffected. A comment failing leaves the item open (the close is skipped for it, so no silent close without the comment): `gh pr comment ... && gh pr close ...`.
   - Idempotence: only open pull requests are listed, so a repeated run finds nothing already closed (TC-016); a pull request whose comment succeeded but close failed gets a second comment on the next run, an accepted rare case.
6. Kept pull requests and their notices are not read for notices and not commented (FR-002, 003, 004).

### Validation, errors, concurrency, compatibility

- Tags used in `--search` and comparisons passed the `^v[0-9]+\.[0-9]+\.[0-9]+$` match, so no value from GitHub is evaluated as code; numbers are checked `^[0-9]+$` before use. The commit subjects are compared, never evaluated.
- Scheduled and manual runs may overlap: the first to comment/close wins; a second run sees the item closed. No lock is added.
- Compatibility: projects with the old workflow keep the old behaviour until their update pull request merges. The label `factory-update` and the head `factory/update-<tag>` are those of the existing workflow; no change in the new release's branch, title or notice title. Tokens: `FACTORY_TOKEN` already has pull request and issue write permission used by the notice and the merge.
- A declined release (closed, unmerged PR of `$TAG`) exits before step 2: nothing is closed (TC-012b). `off` and "no newer release" never reach the step (TC-012a, c).

## Files to change

| File | Change |
|---|---|
| `templates/github/workflows/factory-update.yml` | Design 2, 3, 5 in the Update step; header comment sentence |
| `core/docs/UPDATING.md` | section *Update through a pull request*: one paragraph (FR-010) |
| `changelog.d/209.md` | `Step: minor` (new workflow behaviour a project sees), `### Changes`, the sentence of FR-010 (check with `tools/release.sh check`) |
| `tests/update-supersede.test.sh` | new: all `TC-` of this change |

Manual follow-up: none.

## Test files per case

All in `tests/update-supersede.test.sh` (picked up by `tests/run.sh`), in the style of `tests/update-ref.test.sh`: extract the `run:` blocks of the workflow, run them with `bash -e` against a stub `gh` that holds PRs, issues, labels, commits, states and logs every call, a bare origin with real branches, and a stub `factory`.

| Cases | Part of the file |
|---|---|
| TC-001..TC-003, TC-008, TC-016 | closing: factory-only pull requests, notices, numeric order, missing notice, repeated run |
| TC-004..TC-007, TC-010 | kept pull requests, "holds your changes" lines, none when nothing outdated |
| TC-009, TC-011, TC-012 | own pull request, ignored items, no-op runs (job `if:` read from the file for `off`) |
| TC-013..TC-015 | `FACTORY_UPDATES` values, held update, failed merge, branches kept |
| TC-017..TC-019 | text checks of `core/docs/UPDATING.md`, the workflow header, `changelog.d/*.md` |
| TC-020 | runs `bash tests/update-ref.test.sh` on the changed workflow |

## Technical IDs

| ID | Description | Covers |
|---|---|---|
| TS-SUPERSEDE-001 | Outdated pull requests: open, label `factory-update`, head `factory/update-vX.Y.Z`, numerically older than `$TAG`; own and newer ones never touched | FR-SUPERSEDE-001, 006, 007 |
| TS-SUPERSEDE-002 | Factory-only test: every commit subject equals the update subject of its tag; otherwise kept | FR-SUPERSEDE-001, 002 |
| TS-SUPERSEDE-003 | Notice text gets one "holds your changes" line per kept pull request, rewritten at each run | FR-SUPERSEDE-005 |
| TS-SUPERSEDE-004 | After the new pull request and notice exist: comment then close each factory-only pull request and its exact-title open notice; no branch deletion | FR-SUPERSEDE-003, 004, 006 |
| TS-SUPERSEDE-005 | Closing sits in the Update step, independent of `FACTORY_UPDATES`, `hold` and the Merge step; the declined exit precedes it | FR-SUPERSEDE-008, 009 |
| TS-SUPERSEDE-006 | Documentation, header comment and changelog fragment | FR-SUPERSEDE-010 |

## Risks

- `gh pr view --json commits` returns up to 100 commits; a pull request with more is unlikely, and an incomplete list could only hide the owner's commits beyond it. Mitigation: a list of exactly 100 subjects keeps the pull request open.
- `gh issue list --search` is fuzzy; the exact title comparison in bash is the real filter.
- The stub `gh` of the tests must answer the exact calls above (`pr list --label --state open --json number,headRefName`, `pr view --json commits`, `issue list --json number,title`, `pr/issue comment`, `pr/issue close`); the tests lock the call forms, so the implementation uses these.

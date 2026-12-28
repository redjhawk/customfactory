# Merge of the base branch after the TDD red commit: technical specification

Functional specification: [functional.md](functional.md). Issue #197 (part of #196). Test cases: `docs/changes/2026-12-24-1409-issue-197-196-keep-both-sides-of-a-conflict-of-ad/testcases.md`.

## Tiers

- **Bash scripts (`core/bin`)**: affected. `factory.sh` (`resolve_conflicts`, `merge_conflict_stop`, `sync_base`), a new helper file `core/bin/mergeboth.sh`, `progress.sh` (a note on the running stage).
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected. The stop reason `merge-conflict` and its comment marker are unchanged.
- **Prompts, skills, templates, install.sh, evals**: not affected. The merge agent prompt is unchanged: it still gets only the files that are not resolved by the factory.
- **Persistence**: the progress comment gains an optional `note` string per stage (see Design). Old comments without it render as before. No file, `state.json` key or migration; nothing to roll back.
- **API contract**: none.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `docs/FUNCTIONAL_SPECIFICATIONS.md` (link to `base-merge/functional.md`), a `changelog.d/` fragment.

## Design

### `keep_both_files` (new, `core/bin/mergeboth.sh`, sourced by `factory.sh` after `gates.sh`)

`keep_both_file <path>`: tries to resolve one unmerged file by keeping both sides. Returns 0 and leaves the resolved content in the working tree (not staged) when every conflicted block is additions-only; returns 1 and changes nothing otherwise.

1. Every one of the index stages 1 (ancestor), 2 (change, "ours") and 3 (base, "theirs") must exist for the path (`git ls-files -u -- <path>` lists three entries); otherwise return 1 (delete/modify, add/add, rename: FR-BASEMERGE-005). A rename on the base branch shows up as the path deleted there, so it is delete/modify.
2. Extract the three versions to a temporary directory (`git show :1:<path>` etc.). A file with a NUL byte in any version (`grep -qP '\x00'`/`tr`-based check) is binary: return 1.
3. `git merge-file -p --diff3 -L ours -L base -L theirs ours base theirs` writes the merge with the ancestor version in each block (markers `<<<<<<< ours`, `||||||| base`, `=======`, `>>>>>>> theirs`; never `zdiff3`, which would move common lines out of the block). An exit status above 127, or any other failure, returns 1. Status 0 with no markers (the merge combined by itself) returns 0 with that content.
4. One `awk` pass over the output reads each block as three line lists and tests FR-BASEMERGE-003: the ancestor list must be a subsequence of the change's list and of the base's list (every ancestor line kept, unchanged, in order). Lines outside blocks are copied. Each qualifying block is written as the change's lines, then the base's lines. If any block fails, the pass prints nothing and exits 1 for the whole file, so a file is never half-merged (TC-011).
5. The result replaces the file in the working tree only after the pass succeeded.

Why not "git merge -X ours/union": `union` keeps both sides but also resolves blocks where a side changed an ancestor line (TC-008..TC-010 must stop), and its order is not specified for the change. The explicit check on the ancestor version is the decision rule.

### `resolve_conflicts` (factory.sh)

Mode `no-tests` (after the TDD red commit) becomes:

1. Same entry checks: `MERGE_HEAD` set, a non-empty list of unmerged files.
2. Split the unmerged files into locked (match `FACTORY_TEST_FILE_PATTERN`, or a `FACTORY_LOCKED_EXTRA` glob: `lock_files` of `gates.sh` lists them) and others.
3. A sensitive file in either list: log and return 1 before anything else (FR-BASEMERGE-007, TC-017).
4. For each locked file run `keep_both_file`. The files that fail are collected in `MERGE_STOP_FILES`; if there are any, log `merge conflict in locked test files where a side changed existing test lines, left to the owner: <files>` and return 1. Nothing was staged and the merge agent did not run (TC-008..TC-015). Files are tried in sorted order and all are named (TC-012). The working tree writes of the successful files are undone by the abort in `merge_conflict_stop` (`git merge --abort`).
5. Every file resolved is staged (`git add`) and logged: `merge conflict in <file>: merged keeping both sides (the change's lines, then the base's)`; the names go to `BOTH_FILES`.
6. The other (unlocked) files go to the merge agent exactly as now (`MERGE_FILES` is only those files; `run_agent merge`, the marker check, `git add`). When no unlocked file is left, the agent is not run. The marker check also covers the files kept by both sides (TC-018).
7. On success: `progress_note "merged keeping both sides: <files>"` (below).

Mode `any` (the merge before the tests stage, FR-BASEMERGE-010, TC-019) is unchanged: it never calls `keep_both_file`, and the log has no "keeping both sides" line. `sync_base` is the only caller of `no-tests` now, and the merge stage of #108 will call it the same way (TC-020 calls `resolve_conflicts no-tests` on a repository in a merge state).

`merge_conflict_stop`: when `MERGE_STOP_FILES` is not empty, the stop comment reads "Merging `<base>` into `<branch>` <when> stopped on a conflict in the locked test files `<files>`: a side changed existing test lines, so the owner decides." followed by the merge output block and the existing "Resolve it on the branch and run the factory again."; otherwise the text is unchanged. The stop reason stays `merge-conflict`.

`sync_base`: no change in the flow. After a successful `resolve_conflicts no-tests`, `relock_tests` and the merge commit run as today, so the merge commit becomes `test_ref` and `tests.lock` is recomputed (FR-BASEMERGE-008, TC-005). The suite and the gates that follow are unchanged (TC-021).

### Progress comment and log (FR-BASEMERGE-009)

- Log: the line of step 5, and `log` of `sync_base` as today.
- `progress_note <text>` (progress.sh): `progress_apply 'note($t)' --arg t "$1"`. `note` in the jq definitions sets `.note` on the running stage, appending to an existing note with `; ` so two merges in one run keep both. The running stage is the implement stage, since `sync_base` runs inside it; when none runs (the `waiting-issue` path calls `sync_base` from the main loop) the filter changes nothing and the log line remains.
- `running` (a new attempt) resets `.note` to `""`, like `reason` and `detail`; `progress_back` starts a new section, whose stages begin without a note.
- `mdline` is followed, for a stage with a non-empty `note`, by a line `<br>↳ <note>` in the same list item: `"  \n  <sub>note</sub>"` is avoided; the rendered line is the stage line, two spaces, newline, then `    _<note>_  ` (an indented italic line). Output without a note is unchanged byte for byte (TC-007).
- The note text lists the files by path in backticks, so TC-006 finds each name in the comment read back from the stubbed `gh`.

### Concurrency, errors, compatibility

One run per issue; no concurrent write. Any failure of the helper (a missing tool, an unreadable index entry) returns 1, which is the stop for the owner: the safe side. The helper uses only `git`, `awk` and `mktemp`, already required. Text files use LF or CRLF alike: `git merge-file` keeps the lines as they are, and the subsequence test compares whole lines including a trailing CR. A file without a final newline is handled by `git merge-file`; the awk pass reads lines and writes them with `\n`, so the helper appends the newline only when the output of `merge-file` had one (checked with `tail -c1`).

## Refactoring

None.

## Files to change

- `core/bin/mergeboth.sh` (new): `keep_both_file`.
- `core/bin/factory.sh`: source `mergeboth.sh`; `resolve_conflicts`; `merge_conflict_stop`.
- `core/bin/progress.sh`: `note` jq definition, `progress_note`, `running` resets the note, `render` shows it.
- `core/docs/WORKFLOW.md`: where the base branch is merged (before the tests stage; before each implementation round; at the merge stage of #108 when it exists) and the keep-both rule, the change's lines first.
- `docs/OPERATING.md`: the `merge-conflict` row: the owner is asked about a locked test file only when a side changed existing test lines.
- `docs/FUNCTIONAL_SPECIFICATIONS.md`: link to `docs/specifications/base-merge/functional.md`.
- `changelog.d/<name>.md` (new fragment): "A conflict in a locked test file where the change and the base branch only added lines is resolved by keeping both sides, instead of stopping the run."
- `tests/base-merge.test.sh` (new), `tests/base-merge-docs.test.sh` (new).

## Test files per test case

| TC | File |
|---|---|
| TC-001 to TC-019, TC-021 | `tests/base-merge.test.sh` (integration: bare origin, a clone past red, real `factory.sh` merge code, stub agent and `gh` as in `tests/progress-comment.test.sh`) |
| TC-020 | `tests/base-merge.test.sh` (unit: source `factory.sh` functions, a repository in a merge state, call `resolve_conflicts no-tests`) |
| TC-022 to TC-024 | `tests/base-merge-docs.test.sh` (static: key phrases in `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `changelog.d/`) |

## Technical IDs

- **TS-BASEMERGE-001** (`keep_both_file`: three index stages, binary check, `git merge-file --diff3`, per-block subsequence test, change-then-base output, all-or-nothing per file): FR-BASEMERGE-001, FR-BASEMERGE-002, FR-BASEMERGE-003, FR-BASEMERGE-004, FR-BASEMERGE-005.
- **TS-BASEMERGE-002** (`resolve_conflicts no-tests`: locked/other split, sensitive check first, stop with `MERGE_STOP_FILES` before any staging, agent only for the other files, marker check on all): FR-BASEMERGE-004, FR-BASEMERGE-006, FR-BASEMERGE-007, FR-BASEMERGE-010.
- **TS-BASEMERGE-003** (`merge_conflict_stop` text naming the files and "changed existing test lines"): FR-BASEMERGE-004.
- **TS-BASEMERGE-004** (`sync_base` relock and test reference unchanged for a merge resolved this way): FR-BASEMERGE-008.
- **TS-BASEMERGE-005** (log line and `progress_note` on the running stage): FR-BASEMERGE-009.
- **TS-BASEMERGE-006** (documentation, specification link, changelog fragment): FR-BASEMERGE-011.

## Manual follow-ups

None.

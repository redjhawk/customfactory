# Technical specification: sandbox placeholders (#64)

Functional specification: `functional.md`. Test cases: `docs/changes/2026-12-04-2248-issue-64-local-runs-commit-the-empty-placeholder/testcases.md`.

## Design

One new helper, `drop_placeholders`, in `core/bin/lib.sh`. It runs right after every `claude -p` call ends, before anything checks or commits the stage's changes. Removing the file from the worktree makes every later consumer blind to it: `checkpoint` (`git add -A`), `changed_paths`/`changed_files`, the gates, the `git add -- $files` and `git add -A` in `factory.sh`, and `repair.sh`. No consumer changes. This is option 1 (second variant) of the issue, defined by file properties and not by names, so it holds when Claude Code changes its deny list.

### `drop_placeholders` (`core/bin/lib.sh`)

1. Strip the factory's block from the clone's exclude file (see "Unremovable placeholders"). It is the file given by `git rev-parse --git-path info/exclude`.
2. List candidates with `git ls-files -z -o --exclude-standard`. This gives untracked, not ignored files, one entry per file (no `--directory`), at any depth. Tracked files are never listed (FR-006, 007). Ignored files are never listed (TC-011).
3. For each path, keep it only when `[ -f p ] && [ ! -L p ] && [ ! -s p ] && [ ! -w ]` fails closed on the permission bit. Use a mode test that does not depend on the user: `find -P p -maxdepth 0 -type f -size 0 ! -perm -u+w`. Root would pass `-w` on a mode-444 file, so the test reads the mode bit and not effective access. Symlinks, directories, non-empty files and writable files are skipped (FR-005, 006, TC-012).
4. `rm -f -- p`. On success, `log "removed sandbox placeholder $p"` (one line per path, FR-003). When the file still exists afterwards, `log "could not remove sandbox placeholder $p"` and add it to the exclude block.
5. Always return 0; the run continues (FR-009). No output when there is no placeholder (FR-003, TC-004).

### Unremovable placeholders (FR-009, TC-013, TC-014)

A file in a non-writable directory stays. To keep it out of `git add -A` and `git ls-files -o --exclude-standard` (the source of `changed_paths`), append to the exclude file one block: the line `# agent-factory placeholders`, one root-anchored line `/<path>` per file, glob characters (`*?[]\`, leading `#` or `!`) escaped with `\`, and the end line `# end agent-factory placeholders`. Step 1 of the next call strips only the lines from the start marker to the end marker, both included, so the entries never outlive the stage that made them and the owner's own lines, before or after the block, are kept. The exclude file is local to the clone and never committed. The exclude file is shared by worktrees; parallel reviewers only add and strip the same block, so a race can lose an entry at worst, and the stage that wrote it is then in the same state as before this change.

### Call sites

- `run_agent` (`core/bin/lib.sh:532`): call `drop_placeholders` right after the `claude -p` command, before `agent_log` and before the `agent_failed` branches, so a failing agent leaves no placeholder either. It covers `spec`, `tests`, `code`, `merge`, `verify`, `review`, `triage` and `tickets` (`tickets.sh` uses `run_agent`). Reviewers run in parallel subshells; `rm -f` is idempotent, so a double removal at worst logs one more line.
- `run_repair_agent` (`core/bin/repair.sh:114`): call it after its `claude -p` (line ~139) and before `check_fix`, so the `git add -A` at line 198 is clean (FR-001, TC-017).
- Recreation after a reset (FR-010): the call is per agent run, not per factory run, so a placeholder the sandbox creates in a later stage is removed again (TC-015, TC-016).
- `checkpoint`, `prepare_tests`, `factory.sh` and the gates: unchanged.

### Interfaces, data, errors

- No state, persistence, schema, migration or API change. No new configuration variable. No `delete.txt` involvement.
- Data at risk: only a file that is untracked, not ignored, 0 bytes, regular and without owner write permission. An agent that wants such a file must make it writable or give it content.
- Compatibility: a run without placeholders behaves and logs as before. Placeholders already committed by 0.5.x runs are out of scope.
- Concurrency: see the call sites; `git ls-files` is read-only.

## Tiers

- Bash scripts (`core/bin/lib.sh`, `core/bin/repair.sh`): changed.
- Node supervisor (`core/bin/supervisor.mjs`): not affected, it never commits an agent's files.
- Prompts (`core/prompts`) and skills: not affected, the agents are not told about the sandbox files.
- Installer, templates, evals: not affected.
- Docs: `CHANGELOG.md` entry under a new version and `core/VERSION` bump (patch). `README.md` unchanged.

## Files to change

- `core/bin/lib.sh`: add `drop_placeholders`; call it in `run_agent`.
- `core/bin/repair.sh`: call it in `run_repair_agent`.
- `core/VERSION`, `CHANGELOG.md`: release entry (patch).
- Tests: `tests/placeholders.test.sh` (new), `tests/e2e.test.sh` (extended). Pick up by `tests/run.sh` if it globs `*.test.sh`; otherwise add the file there.

No manual follow-up outside the editable paths.

## Technical requirements

- **TS-PLACEHOLDER-001** (FR-001, 002, 005, 006, 007, 008): `drop_placeholders` selects by file properties only (untracked, not ignored, regular, not a symlink, 0 bytes, owner write bit off), at any depth, and removes it before the stage's changes are checked or committed.
- **TS-PLACEHOLDER-002** (FR-003): one `log` line per removed path; nothing when none.
- **TS-PLACEHOLDER-003** (FR-004): checks need no change because the file is gone before they run (`changed_paths`, gates).
- **TS-PLACEHOLDER-004** (FR-009): a failed removal logs, excludes the path through the clone's `info/exclude` block, and returns 0.
- **TS-PLACEHOLDER-005** (FR-010, FR-001): called after every `claude -p` in `run_agent` and in `repair.sh`, on every agent run.

## Test plan

Fake `claude` agents and throw-away repositories with an origin, as `tests/gates.test.sh` builds them. `tests/placeholders.test.sh` sources `core/bin/lib.sh`; create files with `: > f; chmod 444 f`.

| TC | Test file | Notes |
|---|---|---|
| TC-001 to TC-015, TC-018 | `tests/placeholders.test.sh` | call `drop_placeholders`, then `checkpoint` and `changed_paths`/`changed_files`; TC-005, 006, 014, 018 call `is_sensitive` and the gates functions of `core/bin/gates.sh`. TC-013 and 014 skip with a stated reason when `id -u` is 0. |
| TC-016 | `tests/e2e.test.sh` | the fake agent creates the placeholders in every stage; assert on each stage commit and the pushed branch. |
| TC-017 | `tests/placeholders.test.sh` | run `core/bin/repair.sh` with a fake `claude` that leaves a placeholder, as the existing tests drive it; when its setup is too heavy, assert that the commit of the repair branch has no placeholder. |

## Risks

Low. The helper deletes only empty, read-only, untracked, unignored files, which the sandbox owns. Rollback: revert the commit.

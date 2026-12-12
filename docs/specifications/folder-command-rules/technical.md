# Technical specification: folder command rules (#103)

Functional specification: `functional.md`. Test cases: `docs/changes/2026-12-10-1940-issue-103-102-rewrite-command-rules-that-end-in-a/testcases.md`.

## Design

Two small additions, no new setting, no API.

1. **The rewrite lives in `install.sh`, not in `core/bin/update.sh`.** `factory update` downloads the new release and runs *that release's* `install.sh` on the project (`core/bin/update.sh:69`). The installed `update.sh` is the old version on the update that introduces this change, so code placed there would run one update late (FR-FOLDERRULE-007). The installer is the new code, takes `--dry-run` (FR-FOLDERRULE-008), and its report is what `update.sh` prints (`tee`) and puts in the `--summary` file under "What the installer did" (FR-FOLDERRULE-004). `update.sh` needs no change.
2. **`factory doctor` checks the effective values** with a small function shared nowhere else: it reads the loaded arrays, so commented-out lines and undeclared components are ignored for free (FR-FOLDERRULE-009, TC-021).

### `install.sh`: `fix_folder_rules`

Called in the install/update section right after `seed_file ... .factory/config.sh` (line ~273), only when `.factory/config.sh` is a regular file. It is not called by `--uninstall`.

A rule is matched by the bash regex `Bash\(([^()]+/):\*\)` and rewritten to `Bash(\1*)`. `[^()]+` needs a non-empty prefix ending in `/`, so `Bash(/:*)`, `Bash(:*)`, `Bash(npm test:*)`, `Bash(bash -n:*)` and `Bash(bash tests/*)` never match (FR-003, TC-007). The text is matched anywhere in the file, so every array form, every component function and commented lines are covered (FR-001), with no parsing of the shell.

Byte-exact rewrite (FR-002, TC-006): do not use `sed -i`, `awk` or `$(...)` (they add or strip the final newline, drop CR handling differences, or replace the file and its mode). Instead:

1. `IFS= read -r -d '' content <config.sh || true` reads the whole file (a file without NUL; `read -d ''` keeps CR, tabs and a missing final newline).
2. Loop with `while [[ $rest =~ $re ]]`: append `${rest%%"${BASH_REMATCH[0]}"*}` and the new text to `out`, record `before → after` in the list, continue with `rest=${rest#*"${BASH_REMATCH[0]}"}`. Leftmost-first order gives one list entry per occurrence, in file order.
3. When the list is empty: write nothing, note nothing (FR-005, FR-006, TC-008, TC-011).
4. Otherwise, unless `DRY=1`, write with `printf '%s' "$out" >.factory/config.sh`. Writing in place truncates and keeps the inode and the mode (0640 stays). `DRY=1` writes nothing and does not touch the mtime (TC-013).
5. For each list entry `note rewritten "<before> → <after>"`.

Report: the final loop prints `  %-13s %s` per note, so a line reads `  rewritten     Bash(bash tests/:*) → Bash(bash tests/*)`. The line contains `<before> → <after>` as the test cases require (`grep -F`). Add `rewritten` to the `for k in ...` summary list (`added updated ... rewritten`), so `done: 1 rewritten` shows the count. A project with no such rule gets no `rewritten` line and no count, and the text "command rule" appears nowhere (TC-008). In dry-run the same notes print, and the "dry run: nothing changed" suffix already says nothing was written.

Idempotence (FR-006): the working form does not match the regex, so a second run finds nothing.

Seed rule kept: the header comment of `install.sh` (line 16) says the seeds are never touched; change it to name this one exception. An absent `config.sh` is skipped (FR-005, TC-009). A fresh install seeds `templates/config.sh` first; it holds no folder rule, so nothing is reported.

Encoding: bash `=~` on a non-UTF-8 file works on bytes under `LC_ALL=C`; set `LC_ALL=C` for the function (`local LC_ALL=C`) so odd bytes cannot break matching.

### `core/bin/doctor.sh`: warning

A function `folder_rules <setting> [<component>]` run for the top level (after the "Configuration" ok line, flat or not) and, inside the existing per-component subshell, for each component (the subshell already calls `activate_component`, so `FACTORY_CODE_COMMANDS` and `FACTORY_VERIFY_COMMANDS` hold that component's effective value). Inside the subshell the output uses the existing protocol `warn<TAB>msg`, which the loop prefixes with `component <name>: `, so the component name is part of the warning (FR-009, TC-017).

For each element `r` of `${FACTORY_CODE_COMMANDS[@]+...}` and `${FACTORY_VERIFY_COMMANDS[@]+...}` matching `^Bash\(([^()]+/):\*\)$`, print:

`warn  FACTORY_CODE_COMMANDS: Bash(bash tests/:*) matches no command under the folder; write Bash(bash tests/*)`

Rules:

- It uses `warn`, which only counts a warning; the exit status stays `[ "$errors" -eq 0 ]` (FR-010, TC-018).
- No warning without a match (FR-011, TC-019).
- Top level: when components are declared, the top-level arrays are still checked (the top-level value is effective for any code not bound to a component); a rule appearing both at top level and in a component gives separate warnings, only the component's naming it (TC-017). Read the top-level arrays before the component loop, because `activate_component` unsets the settings in its subshell only.
- Doctor stays read-only.

## Tiers

- Bash scripts: `install.sh`, `core/bin/doctor.sh` changed. `core/bin/update.sh`: not affected (reason above), but its header comment's "Your configuration ... never touched" is amended to name the exception.
- Node supervisor: not affected.
- Prompts, skills, evals: not affected.
- Templates and examples: `examples/monorepo/config.sh` corrected; `templates/` hold no folder rule (TC-023 checks).
- Persistence, migration, API contract: none. The rewrite changes a file that the owner reviews in the update pull request (it is a text change in a tracked file; rollback: revert the commit). Data at risk: only the text of matching rules.
- Concurrency: none (the installer already refuses a dirty tree unless `--allow-dirty`).
- Compatibility: Claude Code rule `Bash(p/*)` is the documented working form; older factory versions read the same config unchanged.

## Files to change

- `install.sh`: `fix_folder_rules`, the call, `rewritten` in the summary, header comment.
- `core/bin/doctor.sh`: warning.
- `core/bin/update.sh`: header comment only.
- `docs/MONOREPOS.md` (line 31), `examples/monorepo/config.sh` (line 66): `Bash(bash tools/tests/*)`.
- `docs/CONFIGURATION.md`: how to grant a folder of scripts and why `/:*` matches nothing.
- `core/docs/UPDATING.md`: a paragraph on the rewrite and its notice; table row (line 209) split so only `.factory/local/` is "never touched" and `config.sh` says "never touched, except that folder command rules are rewritten".
- `CHANGELOG.md`, `core/VERSION`: release entry (patch bump, mentions folder command rules).
- This repository's own `.factory/config.sh` (line 26) is a project file the code stages may not edit: **manual follow-up**: the owner runs `factory update` after the release, which rewrites it. No test depends on it.
- Tests (new or extended): `tests/folder-rules.test.sh` (new; add it to the list in `tests/run.sh:18`, which is outside the editable test paths only as a runner list, `tests/run.sh` is editable), `tests/install.test.sh`, `tests/static.test.sh`.

## Technical requirements

- **TS-FOLDERRULE-001** (FR-001, 002, 003, 005, 006): `install.sh` rewrites `Bash\(([^()]+/):\*\)` into `Bash(\1*)` over the whole text of `.factory/config.sh` with a bash loop that preserves every other byte and the file mode; no match means no write and no note.
- **TS-FOLDERRULE-002** (FR-004, 008): each occurrence becomes a `rewritten` note `<before> → <after>`, printed by the installer's report (so in `update`'s output and `--summary` file); with `--dry-run` the notes print and nothing is written.
- **TS-FOLDERRULE-003** (FR-007): the rewrite is in the new release's `install.sh`, which every `factory update` runs, whatever updater was installed.
- **TS-FOLDERRULE-004** (FR-009, 010, 011): `doctor.sh` warns per effective folder command rule of `FACTORY_CODE_COMMANDS` and `FACTORY_VERIFY_COMMANDS`, top level and per component, with `warn` only.
- **TS-FOLDERRULE-005** (FR-012 to 015): documentation, example, changelog and version changes listed above.

## Test plan

Offline bash tests. Install tests build a local release as `tests/install.test.sh` does (line ~161: `--repo file://... --ref v9.9.9`); doctor tests use a temporary project like `tests/components.test.sh`.

| TC | Test file | Notes |
|---|---|---|
| TC-001 to TC-011, TC-013, TC-014 | `tests/folder-rules.test.sh` | run `install.sh --from "$ROOT" --target <tmp project>` (or `factory update` against a local release) on a project with a committed `.factory/config.sh`; compare with literal expected files via `cmp`; check mode with `stat -c %a`; TC-006 uses `printf` for CRLF and no final newline |
| TC-012 | `tests/install.test.sh` | install a previous-layout project whose `core/bin/update.sh` has no rewrite step (copy of the v0.8.2 script), run its `factory update` against a local release of this tree, check the config after one run |
| TC-015 to TC-019, TC-021 | `tests/folder-rules.test.sh` | run `core/bin/doctor.sh` in a temporary git project with an `origin`; assert on lines and exit status; network and `gh` checks give warnings or errors that equal in both compared projects (TC-018 compares codes and counts) |
| TC-020, TC-027 | `tests/folder-rules.test.sh` | sequence doctor, `update --dry-run`, `update --summary`, doctor, update |
| TC-022 to TC-026 | `tests/static.test.sh` | `grep -F`/`grep -E` over the listed files; TC-023 whitelists `docs/CONFIGURATION.md`, `core/docs/UPDATING.md`, `install.sh`, `core/bin/doctor.sh`, `tests/`, `docs/specifications/`, `docs/use-cases/`, `docs/changes/`, `CHANGELOG.md` |

## Follow-up: the changelog check names its section (#115)

Functional requirements FR-FOLDERRULE-015 and FR-FOLDERRULE-016. Test cases: `docs/changes/2026-12-11-0410-issue-115-85-87-tc-026-pins-the-folder-rules-entr/testcases.md` (its TC-026 to TC-031 are numbered in that change's catalogue; its TC-027 is not the TC-027 of the table above).

### Design

`tests/static.test.sh` line 168 selects the topmost section (`n == 1`). Replace it with a check on the `## 0.10.0` section, in two small shell functions defined above it (no new file, no new dependency):

- `changelog_section <file> <version>`: prints the lines of the section whose heading starts with `## <version>` followed by a space or the end of the line, up to the next `## ` heading, heading included. Implementation: `awk -v v="$2" '/^## / {on = (index($0, "## " v) == 1 && (length($0) == length("## " v) || substr($0, length("## " v) + 1, 1) == " "))} on' "$1"`. Plain string comparison, so the dots in `0.10.0` are not regex wildcards. `### 0.10.0` does not start with `## `+version, `## 0.10.1` fails the following-character test, and a bullet mentioning 0.10.0 is not a heading, so none of them opens the section.
- `folder_rules_entry_problem <file>`: prints nothing when `changelog_section <file> 0.10.0 | grep -qi 'folder command rule'` succeeds, otherwise `the ## 0.10.0 section of <file> has no entry on folder command rules`. An absent section gives empty output, so grep fails and the problem is reported: no vacuous pass (TC-029). The message names `0.10.0` in every failing case (TC-028, TC-029).

TC-026 calls it on `CHANGELOG.md` and keeps its name line (`TC-026 CHANGELOG.md has an entry for folder command rules`) so the `ok` line stays (TC-031). TC-027 to TC-029 build temporary changelogs with `mktemp -d` (removed afterwards) and call the same function: pass, fail naming 0.10.0 on a mention in another section, fail on a missing heading (with `### 0.10.0`, `## 0.10.1` and a bullet mentioning 0.10.0 as decoys). TC-030 reads `changelog_section CHANGELOG.md 0.11.0` and asserts no `folder command rule` (case-insensitive) line, and that the section is still non-empty.

### Files to change

- `tests/static.test.sh`: the two functions, TC-026 rewritten, TC-027 to TC-030 added. TC-031 is the run of this file itself (and of `tests/run.sh`); no extra file.
- `CHANGELOG.md`: delete line 8 (the "Nothing changes for folder command rules…" bullet) from the 0.11.0 section. Nothing else changes: no version bump and no new entry, since the change affects only a test and a changelog line.
- Not affected: scripts, supervisor, prompts, skills, templates, API contract, persistence. No manual follow-up.

### Technical requirements

- **TS-FOLDERRULE-006** (FR-FOLDERRULE-015): the offline check for the folder command rules entry reads only the `## 0.10.0` section of `CHANGELOG.md`, by exact heading match, and fails with a message naming that section when it is missing or lacks the entry.
- **TS-FOLDERRULE-007** (FR-FOLDERRULE-016): the 0.11.0 bullet is removed; TC-030 pins that the section holds no folder command rules line.

### Risks

Low. The only hazard is the section extraction matching the wrong heading; the fixtures TC-028 and TC-029 cover the decoys. Rollback: revert the commit.

## Risks

Low. The rewrite is limited to one exact text pattern in one file the owner reviews in the update pull request. Main risk: a byte-level change beyond the rule; the loop and the `cmp` test (TC-006) guard it. Rollback: revert the commit; rewritten rules in projects are reverted by reverting their update pull request.

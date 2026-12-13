# Folder command rules: rewriting `Bash(<prefix>/:*)` rules

## Purpose

A Claude Code rule `Bash(<prefix>/:*)` matches no command under the folder: `Bash(bash tests/:*)` refuses `bash tests/install.test.sh`, while `Bash(bash tests/*)` allows it. The factory's own documentation and examples showed the broken form, and projects copied it (issue #79: the developer's `bash tests/*.test.sh` calls were refused). `factory update` rewrites these rules in `.factory/config.sh` and tells the owner what it changed, `factory doctor` warns about any that remain, and the documentation shows the working form.

## Actors

- **Owner**: runs `factory update` and `factory doctor`, reads the update notice, reviews the update pull request.
- **factory-update workflow**: runs `factory update --summary` and opens the update pull request with the summary as its description.

## Definitions

- **Folder command rule**: an entry of the form `Bash(<prefix>/:*)`, where `<prefix>` is any non-empty text without `(` or `)`, and the character just before `:*)` is `/`. Its **working form** is `Bash(<prefix>/*)`. Examples: `Bash(bash tests/:*)` → `Bash(bash tests/*)`; `Bash(bash tools/tests/:*)` → `Bash(bash tools/tests/*)`. Not folder command rules: `Bash(npm test:*)`, `Bash(bash -n:*)`, `Bash(cargo test:*)`, `Bash(bash tests/*)`.
- **Update notice**: what `factory update` prints, and the Markdown summary it writes with `--summary` (the update pull request's description).

## Scope

- `factory update` rewriting folder command rules in `.factory/config.sh`, and reporting it.
- `factory doctor` warning about folder command rules.
- The factory's documentation and examples showing the working form.

## Exclusions

- Validating Claude Code rules in general: any other malformed or useless rule is neither rewritten nor reported.
- Files other than `.factory/config.sh` (for example `.factory/local/`, `.claude/settings.json`) are not rewritten or checked.
- Nothing else in `.factory/config.sh` changes; it otherwise stays "never touched" by an update.

## Behaviour

### `factory update`

- **FR-FOLDERRULE-001**: `factory update` rewrites every folder command rule in `.factory/config.sh` into its working form, wherever it appears in the file: `FACTORY_CODE_COMMANDS`, `FACTORY_VERIFY_COMMANDS`, the same settings inside each component function, arrays written over several lines, and commented-out lines.
- **FR-FOLDERRULE-002**: Apart from the rewritten rules, `.factory/config.sh` stays identical byte for byte (other rules, their order, quoting, comments, whitespace, line endings, the final newline, file mode).
- **FR-FOLDERRULE-003**: Entries that are not folder command rules are never changed, including `Bash(npm test:*)`, `Bash(bash -n:*)` and rules already in the working form.
- **FR-FOLDERRULE-004**: The update notice lists each rule it rewrote, one line per occurrence, as `<before> → <after>` (for example `Bash(bash tests/:*) → Bash(bash tests/*)`), both in the printed output and in the `--summary` file.
- **FR-FOLDERRULE-005**: When `.factory/config.sh` holds no folder command rule, or does not exist, the update leaves it as it is (or absent) and the update notice says nothing about command rules.
- **FR-FOLDERRULE-006**: Running `factory update` a second time changes nothing in `.factory/config.sh` and lists no rewrite.
- **FR-FOLDERRULE-007**: The rewrite happens on the update that installs the version containing this change, whatever earlier version was installed, including versions whose own `factory update` predates this change. The project does not have to update twice.
- **FR-FOLDERRULE-008**: With `--dry-run`, `factory update` lists the rewrites it would make, in the same `<before> → <after>` form, and writes nothing to `.factory/config.sh`.

### `factory doctor`

- **FR-FOLDERRULE-009**: For each folder command rule in the effective value of `FACTORY_CODE_COMMANDS` or `FACTORY_VERIFY_COMMANDS` (the top-level setting, and each declared component's own), `factory doctor` prints a warning that names the setting, the component when the rule belongs to one, the rule, and its working form to write instead.
- **FR-FOLDERRULE-010**: These warnings count as warnings, not errors: they do not change `factory doctor`'s exit status.
- **FR-FOLDERRULE-011**: A configuration without folder command rules gets no such warning.

### Documentation

- **FR-FOLDERRULE-012**: `docs/MONOREPOS.md` and `examples/monorepo/config.sh` show `Bash(bash tools/tests/*)` where they showed `Bash(bash tools/tests/:*)`; no documentation, example or template of the factory shows a folder command rule except to explain why it does not work.
- **FR-FOLDERRULE-013**: `docs/CONFIGURATION.md` says how to grant a folder of scripts (`Bash(<prefix>/*)`) and why `Bash(<prefix>/:*)` matches nothing under the folder.
- **FR-FOLDERRULE-014**: `core/docs/UPDATING.md` says that an update rewrites folder command rules in `.factory/config.sh` and lists them in its notice; its table of what an update changes no longer says that `.factory/config.sh` is never touched without that exception.
- **FR-FOLDERRULE-015**: `CHANGELOG.md` has an entry for the change in its `## 0.10.0` release section, the release that shipped it. The offline tests check that section, whatever release is the latest: a later release passes them without mentioning folder command rules in its own section.
- **FR-FOLDERRULE-016**: The `## 0.11.0` section of `CHANGELOG.md` no longer holds the bullet "Nothing changes for folder command rules: an update from 0.9.x or earlier still rewrites them as 0.10.0 describes." (added only to satisfy the earlier check, issue #115); its other bullets and every other section are unchanged.

## States

- No `.factory/config.sh`, or one without folder command rules: nothing rewritten, nothing reported (FR-FOLDERRULE-005, FR-FOLDERRULE-011).
- Folder command rules present: rewritten and listed by the update; warned about by `factory doctor` until then.
- There is no loading or interactive state.

## Acceptance criteria

1. `FACTORY_CODE_COMMANDS=("Bash(tests/run.sh)" "Bash(bash tests/:*)" "Bash(bash -n:*)")` → after `factory update`: `FACTORY_CODE_COMMANDS=("Bash(tests/run.sh)" "Bash(bash tests/*)" "Bash(bash -n:*)")`, the rest of the file byte for byte the same, and the notice lists `Bash(bash tests/:*) → Bash(bash tests/*)` (FR-FOLDERRULE-001…004).
2. A component function holding `FACTORY_CODE_COMMANDS=("Bash(shellcheck:*)" "Bash(bash tools/tests/:*)")` → `FACTORY_CODE_COMMANDS=("Bash(shellcheck:*)" "Bash(bash tools/tests/*)")` (FR-FOLDERRULE-001).
3. A folder command rule in `FACTORY_VERIFY_COMMANDS` is rewritten too (FR-FOLDERRULE-001).
4. Running `factory update` again on the result: `.factory/config.sh` unchanged, no rewrite listed (FR-FOLDERRULE-006).
5. A config with only `Bash(cargo test:*)`: unchanged after the update, nothing about command rules in the notice, no `factory doctor` warning about them (FR-FOLDERRULE-005, FR-FOLDERRULE-011).
6. `factory doctor` on a config with `FACTORY_CODE_COMMANDS=("Bash(bash tests/:*)")`: a warning naming `FACTORY_CODE_COMMANDS`, `Bash(bash tests/:*)` and `Bash(bash tests/*)`, and the same exit status as without it (FR-FOLDERRULE-009, FR-FOLDERRULE-010).
7. `factory doctor` on a component with a folder command rule: the warning also names the component (FR-FOLDERRULE-009).
8. `factory update --dry-run` on a config with `Bash(bash tests/:*)`: the rewrite is listed and the file is unchanged (FR-FOLDERRULE-008).
9. Updating from a project on the previous release to the release with this change rewrites the rules in that one update (FR-FOLDERRULE-007).
10. A `CHANGELOG.md` whose topmost section is a newer release without any folder command rules bullet, and whose `## 0.10.0` section has the folder command rules entry: the offline tests pass on it. A `CHANGELOG.md` whose `## 0.10.0` section lacks that entry (even if another section mentions folder command rules): they fail, naming the 0.10.0 section (FR-FOLDERRULE-015).
11. The `## 0.11.0` section of `CHANGELOG.md` has no line mentioning folder command rules, and the offline tests pass (FR-FOLDERRULE-015, FR-FOLDERRULE-016).

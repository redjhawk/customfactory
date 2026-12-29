# Optional notes are separate from upgrade notes: technical specification

Functional specification: [functional.md](functional.md). Issue #253 (part of #252). Test cases: `TC-001`..`TC-020` of the change folder.

## Tiers

- **Bash scripts**: affected. `tools/release.sh` (check, apply, header comment) and `core/bin/update.sh` (summary).
- **Workflow template `templates/github/workflows/factory-update.yml`**: affected only in its header comment. The hold logic is unchanged (see Design 3).
- **Supervisor, prompts, skills, evals, `install.sh`**: not affected.
- **Persistence, migrations, API contract, components**: not affected. One component, no contract file, nothing hard to undo, no refactoring. Persistence is `CHANGELOG.md`, `changelog.d/` and the update pull request text.
- **Documentation**: `changelog.d/README.md`, `docs/RELEASING.md`, `core/docs/UPDATING.md`, a changelog fragment.
- **Manual follow-ups** (paths the code stages may not edit), written to `<change folder>/follow-up.md` (FR-UPNOTES-013): `.factory/local/prompts/implement.md` and `.factory/local/prompts/review-spec.md` (describe the two kinds, check that a required action is an upgrade note). This repository's own `.github/workflows/factory-update.yml` receives the header change through the update of the release containing it.

## Design

### 1. `tools/release.sh check` (FR-UPNOTES-001..004)

`check_one` keeps its order of checks (step line, `### Changes` present and with an item, headings, notes sections).
- Heading whitelist becomes `### (Changes|Upgrade notes|Optional notes)` (`grep -vxE`); message `unexpected heading '<h>' (only '### Upgrade notes', '### Optional notes' and '### Changes')`, prefixed by the path (FR-003; case-sensitive, so `### Optional Notes` fails).
- The empty-section test is a loop over the two names `Upgrade notes` and `Optional notes`: when `grep -qx "### $name"` matches and the awk extraction of `- ` lines under it is empty, print `<file>: the '### <name>' section has no '- ' item` (FR-002).
- `next` and `apply` already call `cmd_check` first and `return 1` before touching a file, with its message on stderr (FR-004); no change in logic, only covered by tests.
- Update the header comment (fragment template with `### Optional notes`, `apply` description: upgrade notes, optional notes, changes).

### 2. `tools/release.sh apply` (FR-UPNOTES-005)

In the fragment loop collect `notes` (Upgrade notes) and `optional` (Optional notes) with `section`; build the entry: `## v — date`, then `### Upgrade notes` if `notes` is non-empty, then `### Optional notes` if `optional` is non-empty, then `### Changes`. Fragments are already sorted by issue number, so items keep issue order. No empty heading.

### 3. `factory update --summary` and the hold (FR-UPNOTES-006..010)

`notes()` in `core/bin/update.sh` already extracts the changelog entries of the versions in range. The summary maps headings with sed: `## ` → `### ` (version), `### Upgrade notes` → `#### Upgrade notes`, and now also `### Optional notes` → `#### Optional notes` (`### Changes` is not remapped today; keep it). Each version therefore shows its upgrade notes, then its optional notes, each under its own heading, in the entry's order.

The wrapper heading `## Upgrade notes` printed before the notes would show an "Upgrade notes" heading for optional-only updates (TC-010). It is renamed `## Release notes` (always printed, as today). The summary's closing sentence says the factory merges "unless files are left to merge by hand or a release has upgrade notes" (unchanged text; optional notes are not named).

The hold stays one line of the workflow's Update step: `grep -q '^#### Upgrade notes'` on `summary.md`. It already holds exactly on upgrade notes of any version in range (FR-007, FR-009: published entries use `### Upgrade notes` and are mapped the same way), and `#### Optional notes` never matches (FR-008). Files to merge by hand and failing checks are unchanged. `pr`/unset never merges (Merge step runs only with `auto`; FR-010). So no change to the step's code is needed; tests prove it. Only the header comment changes (FR-UPNOTES-012): add "Only upgrade notes, not optional notes, hold an automatic update."

Compatibility: a heading `#### Optional notes` or a published entry without that section is simply absent; no old release is rewritten.

### 4. Documentation and fragment (FR-UPNOTES-011, 012, 014)

- `changelog.d/README.md` and `docs/RELEASING.md`: define both kinds, the rule "release works as before without the action → optional note", only upgrade notes hold an automatic update, a change the update itself makes is no owner action (example: the update replaces a workflow file the project did not edit → no upgrade note, at most an optional note), templates with `### Optional notes` between `### Upgrade notes` and `### Changes`, `apply` description in that order.
- `core/docs/UPDATING.md`: with `auto` only upgrade notes hold; optional notes appear in the PR and notice under their own heading.
- `changelog.d/253.md`: `Step: minor`, `### Changes` item that optional notes (new section) no longer hold an automatic update, only upgrade notes do. No notes section of its own.

## Validation, errors, concurrency

Fragments are read as data (awk/grep fixed patterns); error messages go to stdout of `check` and stderr of `next`/`apply`, exit 1. No concurrency: the release runs once per day, one run at a time.

## Files to change

- `tools/release.sh`
- `core/bin/update.sh`
- `templates/github/workflows/factory-update.yml` (header comment only)
- `changelog.d/README.md`, `docs/RELEASING.md`, `core/docs/UPDATING.md`
- `changelog.d/253.md` (new)
- `<change folder>/follow-up.md` (new)
- Tests: see mapping below. Existing `tests/install.test.sh`, `tests/update-supersede.test.sh`, `tests/update-ref.test.sh` stay green (the `## Upgrade notes` fixture at `update-ref.test.sh:592` is its own input).

## Technical IDs

| TS | Maps to | Content |
|---|---|---|
| TS-UPNOTES-001 | FR-UPNOTES-001..003 | `check_one`: heading whitelist and empty-section loop |
| TS-UPNOTES-002 | FR-UPNOTES-004 | `next`/`apply` refuse via `cmd_check` before any write |
| TS-UPNOTES-003 | FR-UPNOTES-005 | `apply`: upgrade notes, optional notes, changes |
| TS-UPNOTES-004 | FR-UPNOTES-006 | `update.sh` summary: `#### Optional notes` mapping, `## Release notes` wrapper |
| TS-UPNOTES-005 | FR-UPNOTES-007..010 | hold unchanged: `^#### Upgrade notes` only; proven by tests |
| TS-UPNOTES-006 | FR-UPNOTES-011, 012, 014 | documentation, workflow header, fragment |
| TS-UPNOTES-007 | FR-UPNOTES-013 | `follow-up.md` |

## Test files per test case

- `tests/release.test.sh`: TC-001..TC-008, TC-020.
- `tests/install.test.sh` (summary from a fixture changelog): TC-009, TC-010, TC-014 (summary part).
- `tests/update-supersede.test.sh` (stubbed `gh`, decision step; its `FAKE_NOTES` fixture extended with optional notes): TC-011..TC-015.
- `tests/upgrade-notes-docs.test.sh` (new): TC-016..TC-019.

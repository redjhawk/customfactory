# Test cases: optional notes separate from upgrade notes (#253)

Levels: unit = one script run on fixtures; integration = real scripts and real git repositories in temp dirs (offline, stubbed `gh`); doc = assertion on the text of a documentation file. Suggested files: `tests/release.test.sh` (release tool), `tests/install.test.sh` / `tests/update-supersede.test.sh` (update summary and workflow), a new `tests/upgrade-notes-docs.test.sh` (documentation and follow-up).

## Release tool: fragments

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-001 | FR-UPNOTES-001, UC-UPNOTES-001 | integration | Given four fragments in a temp repo: Changes only; Upgrade notes + Changes; Optional notes + Changes; both notes + Changes, each section with one `- ` item. When `release.sh check` runs on each form. Then exit status 0 for all four. | Each form run alone and all four pending together |
| TC-002 | FR-UPNOTES-002, UC-UPNOTES-002 | integration | Given a fragment with `### Optional notes` followed directly by `### Changes`. When `check` runs. Then exit status not 0 and output contains the fragment path and "Optional notes". | Heading followed only by blank lines; heading at end of file |
| TC-003 | FR-UPNOTES-002, UC-UPNOTES-002 | integration | Given a fragment with an empty `### Upgrade notes` section (prose line, no `- ` item). When `check` runs. Then exit status not 0 and output names the path and "Upgrade notes". | Prose without a dash is not an item; the other section valid |
| TC-004 | FR-UPNOTES-003, UC-UPNOTES-002 | integration | Given a fragment with `### Optional Notes` (capital N). When `check` runs. Then exit not 0 and output names the path and `### Optional Notes`. | Same for `### Notes`, `## Changes`, `# Title`; a valid fragment next to it passes |
| TC-005 | FR-UPNOTES-004, UC-UPNOTES-002 | integration | Given a pending invalid fragment (empty Optional notes) and a snapshot of `CHANGELOG.md`, the fragments and the version file. When `release.sh next` then `apply` run. Then both exit not 0, print the same message as `check` (path + section), and every file is byte-identical to the snapshot. | Heading-error variant (`### Notes`) too; valid fragment alongside is not consumed |

## Release tool: changelog entry

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-006 | FR-UPNOTES-005, UC-UPNOTES-003 | integration | Given fragment A (issue 10) with optional note "opt-A" and fragment B (issue 20) with upgrade note "up-B", both with Changes. When `apply` runs. Then the new `CHANGELOG.md` entry has the headings in the line order `### Upgrade notes`, `### Optional notes`, `### Changes`, with "up-B" under the first and "opt-A" under the second. | Several fragments contribute to the same section: items keep issue order (10 before 20) |
| TC-007 | FR-UPNOTES-005, UC-UPNOTES-003 | integration | Given only a fragment with optional notes. When `apply` runs. Then the entry contains `### Optional notes` and `### Changes` and no `### Upgrade notes` line. | Mirror: only upgrade notes gives no `### Optional notes` heading |
| TC-008 | FR-UPNOTES-005, UC-UPNOTES-003 | integration | Given fragments with neither notes section. When `apply` runs. Then the entry has neither notes heading and no empty heading. | Existing test "leaves out Upgrade notes" stays green |

## Update summary and workflow

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-009 | FR-UPNOTES-006, UC-UPNOTES-004, UC-UPNOTES-005 | integration | Given a fixture `CHANGELOG.md` with 1.7.0 (upgrade note "U1" and optional note "O1") and 1.8.0 (optional note "O2"), installed 1.6.0. When `factory update --summary` runs. Then the summary has a `Upgrade notes` heading with "U1" and an `Optional notes` heading with "O1" and "O2", the Upgrade heading first, each note under its own heading. | Versions in range only: a 1.6.0 note is absent |
| TC-010 | FR-UPNOTES-006 | integration | Given versions with only optional notes. When the summary runs. Then it has an `Optional notes` heading and no `Upgrade notes` heading; mirror case with only upgrade notes has no `Optional notes` heading; no notes at all has neither. | Empty state: never an empty heading |
| TC-011 | FR-UPNOTES-007, UC-UPNOTES-005 | integration | Given `FACTORY_UPDATES=auto`, a summary whose 1.7.0 has upgrade notes and 1.8.0 (newest) only optional notes, no file to merge by hand. When the update workflow's decision step runs (stubbed `gh`). Then the PR is not merged, and the notice starts with "**Your decision is needed:**" and gives the reason that a release has upgrade notes to act on. | Upgrade notes only in the oldest version of the range; in the newest version |
| TC-012 | FR-UPNOTES-008, UC-UPNOTES-004 | integration | Given `auto`, versions 1.7.0 and 1.8.0 with only optional notes, no `*.factory-new`, checks passing. When the decision step runs. Then the PR is merged (stub `gh pr merge` called) and the notice says nothing needs the owner, equal to the no-notes notice, with no "Your decision is needed". | Notice still shows the Optional notes heading |
| TC-013 | FR-UPNOTES-008, UC-UPNOTES-004 | integration | Given `auto`, only optional notes, but a file left to merge by hand (`## To merge by hand`) or failing checks. When the decision step runs. Then the PR is not merged and the notice asks for a decision. | Each reason on its own |
| TC-014 | FR-UPNOTES-009, UC-UPNOTES-006 | integration | Given a published-style entry whose `### Upgrade notes` hold only the line "- Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries.", `auto`. When the summary and decision step run. Then the update is held with "**Your decision is needed:**". | Entry wording unchanged; the existing 9.9.9 fixture of install.test.sh still holds |
| TC-015 | FR-UPNOTES-010, UC-UPNOTES-006 | integration | Given `FACTORY_UPDATES=pr`, then unset, with a release of only optional notes, and again with no notes. When the decision step runs. Then no merge is called and the PR stays open. | Unset variable behaves as `pr`; `off` unchanged |

## Documentation

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-016 | FR-UPNOTES-011, UC-UPNOTES-007 | doc | Given `changelog.d/README.md` and `docs/RELEASING.md`. When read. Then each defines upgrade notes (must do) and optional notes (may do / should know), states that when the release works as before without the action it is an optional note, that only upgrade notes hold an automatic update, and that a change the update itself makes is not an owner action, with the example of a replaced workflow file the project did not edit. | Both files, not one |
| TC-017 | FR-UPNOTES-011, UC-UPNOTES-007 | doc | Given the same two files. When their templates are read. Then the line of `### Optional notes` lies between `### Upgrade notes` and `### Changes`; `docs/RELEASING.md`'s `apply` description lists upgrade notes, then optional notes, then changes. | Order checked by line numbers |
| TC-018 | FR-UPNOTES-012, UC-UPNOTES-007 | doc | Given `core/docs/UPDATING.md` and the header comment of `templates/github/workflows/factory-update.yml`. When read. Then UPDATING.md says with `auto` only upgrade notes hold an update and optional notes appear in the PR and notice under their own heading; the workflow header has one sentence saying only upgrade notes, not optional notes, hold an automatic update. | The sentence is in the leading comment, not in the script body |
| TC-019 | FR-UPNOTES-013, UC-UPNOTES-008 | doc | Given the change folder. When searched. Then a follow-up file (e.g. `follow-up.md`) names `.factory/local/prompts/implement.md` and `.factory/local/prompts/review-spec.md`, describes `### Upgrade notes` only when a project must act and `### Optional notes` for what it may do or should know, and asks the reviewer to check that a required action is an upgrade note. Also, `git diff` of the change leaves those two prompts and `.github/workflows/factory-update.yml` of this repository untouched. | Locked paths unchanged |
| TC-020 | FR-UPNOTES-014 | integration | Given `changelog.d/`. When `release.sh check` runs. Then it passes, and a fragment for issue 253 exists with a `### Changes` item that says optional notes no longer hold an automatic update and only upgrade notes do. | The fragment itself has no notes section needing items |

## Traceability

- FR-UPNOTES-001: TC-001. FR-UPNOTES-002: TC-002, TC-003. FR-UPNOTES-003: TC-004. FR-UPNOTES-004: TC-005. FR-UPNOTES-005: TC-006, TC-007, TC-008. FR-UPNOTES-006: TC-009, TC-010. FR-UPNOTES-007: TC-011. FR-UPNOTES-008: TC-012, TC-013. FR-UPNOTES-009: TC-014. FR-UPNOTES-010: TC-015. FR-UPNOTES-011: TC-016, TC-017. FR-UPNOTES-012: TC-018. FR-UPNOTES-013: TC-019. FR-UPNOTES-014: TC-020.
- Use cases: UC-UPNOTES-001 TC-001; 002 TC-002–005; 003 TC-006–008; 004 TC-009, TC-012, TC-013; 005 TC-009, TC-011; 006 TC-014, TC-015; 007 TC-016–018; 008 TC-019.
- User flows end to end (real scripts, no stubbed logic besides `gh`): write fragment → `check` → `apply` (TC-001, TC-006); changelog → summary → hold or merge decision (TC-009, TC-011, TC-012).

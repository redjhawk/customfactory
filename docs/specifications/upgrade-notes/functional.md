# Optional notes are separate from upgrade notes, and only upgrade notes hold an update

## Purpose

A project with `FACTORY_UPDATES=auto` gets every release that needs nothing from its owner without waiting for them, and still stops when the owner must act. Today a changelog fragment has one notes section, `### Upgrade notes`, for what a project "must or may do", and the `factory-update` workflow holds the update as soon as one version in it has that section, so optional notes hold it like required actions (v1.6.0 was held although none of its three notes needed an action). The fragment gains a second, separate kind of notes, *Optional notes*, that never holds an update. Use case of #252 (issue #253).

## Actors

- **Maintainer**: whoever writes a change of this repository and its changelog fragment (a person or the factory's implement agent), and the spec reviewer who checks it.
- **Owner**: the owner of a project where the factory is installed; reads the update pull request and its notice, merges or closes them.
- **Release**: `tools/release.sh` (`check`, `next`, `apply`) and the daily `auto-release` workflow of this repository.
- **Update workflow**: the `factory-update` workflow every project installs (`templates/github/workflows/factory-update.yml`), with `factory update --summary`.

## Definitions

- **Upgrade notes**: what a project must do for the release to work as before (a token permission to grant, a setting to rename); the `### Upgrade notes` section of a fragment and of a changelog entry.
- **Optional notes**: what a project may do or should know, with nothing required (a new setting worth trying, a behaviour that changed); the `### Optional notes` section of a fragment and of a changelog entry.
- **Held update**: an update pull request that the update workflow, with `FACTORY_UPDATES=auto`, leaves open for the owner, with "Your decision is needed" in its notice.
- **Notice**: the issue `Agent factory <tag> is available` (label `factory-update`) the update workflow opens or refreshes.

## Scope

- The fragment format and `tools/release.sh check`, `next` and `apply`.
- What `factory update --summary` writes (the update pull request's description and the notice) and when the update workflow holds an automatic update.
- `changelog.d/README.md`, `docs/RELEASING.md`, `core/docs/UPDATING.md`, the header comment of `templates/github/workflows/factory-update.yml`, and a `changelog.d/` fragment.

## Exclusions

- Rewriting the notes of releases already published: their `### Upgrade notes` sections keep their wording and keep holding an update.
- Carrying out the actions of upgrade notes automatically.
- `FACTORY_UPDATES=pr` and `off`: unchanged (nothing merges by itself with `pr`; `off` stops the workflow).
- The other reasons that hold an update, files left to merge by hand (`*.factory-new`) and failing checks: unchanged.
- This repository's own `.factory/local/prompts/implement.md` and `review-spec.md` and its own `.github/workflows/factory-update.yml`: the code stages may not edit them (see FR-UPNOTES-013); the workflow receives the change through the update of the release that contains it.

## Behaviour

### Success flows

- A release whose only note is an optional note, `FACTORY_UPDATES=auto`, no file to merge by hand → the notice says nothing needs the owner; the update pull request merges itself once its checks pass; the pull request and the notice show the note under an *Optional notes* heading.
- A release with an upgrade note, `FACTORY_UPDATES=auto` → the pull request stays open; the notice starts with "**Your decision is needed:**" and shows the note under an *Upgrade notes* heading.
- An update across several versions, one of which has upgrade notes → held, whatever the newest version has.
- Pending fragments with an optional note and with an upgrade note → the release's changelog entry has an *Upgrade notes* section, then an *Optional notes* section, then *Changes*.

### Failure flows

- A fragment with an `### Optional notes` (or `### Upgrade notes`) heading and no `- ` item under it → `tools/release.sh check` fails and its message names the file and the empty section; `next` and `apply` refuse to release and print the same message.
- A fragment with a heading other than `### Upgrade notes`, `### Optional notes` and `### Changes` (for example `### Optional Notes`, `### Notes`) → `check` fails, naming the file and the heading.

### Empty states

- A fragment with neither notes section is valid, as today.
- No pending fragment has notes of a kind → the changelog entry has no section of that kind (never an empty heading).
- No version in the update has notes of a kind → the pull request and notice show no heading of that kind.

## Requirements

- **FR-UPNOTES-001**: A fragment may have an `### Upgrade notes` section, an `### Optional notes` section, both or neither, besides its required `### Changes` section; `tools/release.sh check` accepts each of these four forms when every section present has at least one `- ` item.
- **FR-UPNOTES-002**: `tools/release.sh check` fails (exit status not 0) on a fragment whose `### Optional notes` section has no `- ` item, and on one whose `### Upgrade notes` section has no `- ` item; its output names the fragment's path and the section.
- **FR-UPNOTES-003**: `tools/release.sh check` fails on a fragment with any `#`, `##` or `###` heading other than `### Upgrade notes`, `### Optional notes` and `### Changes`; its output names the fragment's path and that heading.
- **FR-UPNOTES-004**: `tools/release.sh next` and `apply` refuse to run when a pending fragment fails the check, printing the check's message, and change no file.
- **FR-UPNOTES-005**: `tools/release.sh apply` writes the release's `CHANGELOG.md` entry with, in this order, an `### Upgrade notes` section holding the upgrade notes of every pending fragment, an `### Optional notes` section holding their optional notes, and the `### Changes` section; within each section the fragments' items keep the issue order of today. A section with no item from any fragment is left out.
- **FR-UPNOTES-006**: The update pull request's description and the notice show, for each version between the installed and the new one, its upgrade notes under a heading `Upgrade notes` and its optional notes under a heading `Optional notes`, each kind under its own heading, upgrade notes first.
- **FR-UPNOTES-007**: With `FACTORY_UPDATES=auto`, an update is held when at least one version between the installed one (excluded) and the new one (included) has an *Upgrade notes* section in its changelog entry; the notice then says "**Your decision is needed:**" with the reason that a release has upgrade notes to act on.
- **FR-UPNOTES-008**: With `FACTORY_UPDATES=auto`, optional notes never hold an update: an update whose versions have optional notes and no upgrade notes, no file left to merge by hand, is merged once its checks pass, and its notice says nothing needs the owner, as for an update with no notes. Files left to merge by hand and failing checks still hold it as today.
- **FR-UPNOTES-009**: An *Upgrade notes* section of a release published before this change holds an update exactly as an upgrade note written after it does (FR-UPNOTES-007), whatever its items say.
- **FR-UPNOTES-010**: With `FACTORY_UPDATES=pr` (or unset), no update pull request merges by itself, whatever notes it has.
- **FR-UPNOTES-011**: `changelog.d/README.md` and `docs/RELEASING.md` describe the two kinds of notes (upgrade notes: what a project must do; optional notes: what it may do or should know), how to choose between them (when the release works as before without the action, it is an optional note), that only upgrade notes hold an automatic update, and that a change the update itself makes in the project is not something the owner must do, with an example (the update replaces a workflow file the project did not edit: no upgrade note; at most an optional note saying what changed). Their fragment and entry templates show the `### Optional notes` section between `### Upgrade notes` and `### Changes`. `docs/RELEASING.md`'s description of `apply` says upgrade notes, then optional notes, then changes.
- **FR-UPNOTES-012**: `core/docs/UPDATING.md` says that with `FACTORY_UPDATES=auto` only upgrade notes (not optional notes) hold an update, and that optional notes appear in the update pull request and its notice under their own heading; the header comment of `templates/github/workflows/factory-update.yml` says in one sentence that only upgrade notes, not optional notes, hold an automatic update.
- **FR-UPNOTES-013**: The change leaves, as a manual follow-up for the owner written in its change folder, the update of `.factory/local/prompts/implement.md` and `.factory/local/prompts/review-spec.md` to describe the two kinds of notes (`### Upgrade notes` only when a project must act, `### Optional notes` for what it may do or should know) and to check that an action a project must take is an upgrade note.
- **FR-UPNOTES-014**: The change adds a `changelog.d/` fragment whose *Changes* say that optional notes, a new section of the changelog, no longer hold an automatic update; only upgrade notes do.

## Acceptance criteria

- A release whose only note is "Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries", written under `### Optional notes`, `FACTORY_UPDATES=auto`, no file to merge by hand → the update is not held; it merges after its checks pass; the notice shows the note under *Optional notes*.
- A release with "Give `FACTORY_TOKEN` the Actions permission" under `### Upgrade notes`, `auto` → held; the notice says "**Your decision is needed:**".
- Installed 1.6.0, latest 1.8.0; 1.7.0 has upgrade notes, 1.8.0 only optional notes → held.
- Installed 1.6.0, latest 1.8.0; 1.7.0 and 1.8.0 have only optional notes → not held.
- A published release whose `### Upgrade notes` hold only optional advice → still held.
- Two pending fragments, one with an optional note and one with an upgrade note → `apply` writes an entry with `### Upgrade notes`, then `### Optional notes`, then `### Changes`.
- A fragment with only optional notes → its entry has `### Optional notes` and `### Changes`, no `### Upgrade notes`.
- A fragment with an `### Optional notes` heading and no item → `check` fails and names the file.
- A fragment with `### Optional Notes` → `check` fails and names the file and the heading.
- `FACTORY_UPDATES=pr`, a release with only optional notes → the pull request stays open for a human.

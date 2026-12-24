# A factory update accepts only a release tag as its ref

## Purpose

A project owner updates the factory to a chosen release, by hand in a terminal or from the `factory-update` workflow, and the requested ref is only ever treated as a release tag. Today the installed workflow (`templates/github/workflows/factory-update.yml`) writes its `ref` input and the repository variables `FACTORY_GIT_NAME`, `FACTORY_GIT_EMAIL` and `FACTORY_UPDATES` into its shell code, anyone allowed to dispatch it can launch it, and `factory update --ref` accepts any value. A crafted ref or variable could then run commands on the runner and reach `FACTORY_TOKEN`. Use case of #148 (issue #149).

## Actors

- **Owner**: the repository owner; runs `factory update` in a terminal and launches the `factory-update` workflow by hand.
- **Other actor**: anyone else able to dispatch the workflow.
- **Schedule**: GitHub's daily run of the workflow.

## Definitions

- **Release tag**: `v` followed by exactly three dot-separated groups of decimal digits, nothing before or after (`v0.8.2`, `v12.0.10`).
- **Empty ref**: a manual run with an empty `ref` input, or `factory update` without `--ref`; it means the latest release.

## Scope

- `factory update --ref <ref>` and `factory update --check --ref <ref>`.
- The `factory-update` workflow every project installs (`templates/github/workflows/factory-update.yml`): who can launch it by hand, how its input and repository variables reach its steps.
- An offline automated check on that workflow file.
- `core/docs/UPDATING.md`, `docs/SECURITY.md` and a `changelog.d/` fragment.

## Exclusions

- Letting `FACTORY_TRUSTED_ACTORS` launch workflows by hand: every workflow keeps the owner rule.
- Pre-release tags (`v1.2.3-rc1`) as update targets.
- The same review of the other workflows (factory, repair, tickets, ...).
- This repository's own `.github/workflows/factory-update.yml`: it receives the fix through the update pull request of the release that contains it.
- The installer's own `--ref` (`install.sh`).

## Behaviour

### Success flows

- `factory update` or `factory update --check` without `--ref`: works on the latest release, as today.
- `factory update --ref v0.8.2` / `--check --ref v0.8.2`: works on that release, as today.
- The owner launches the workflow by hand with an empty `ref`: it checks the latest release and behaves as the daily run does.
- The owner launches it with `ref` = `v0.8.2`: it checks and updates to that release, as today.
- The daily scheduled run: unchanged.
- A repository variable holding quotes, spaces or shell metacharacters (`FACTORY_GIT_NAME` = `O'Brien "x"`) is used as that exact value (the update commit's author name is exactly `O'Brien "x"`) and never changes the commands the step runs.

### Failure flows

- `factory update --ref <value>` or `factory update --check --ref <value>` with a value that is neither empty nor a release tag: exits with a non-zero status and an error message that names the value received and the expected format `vX.Y.Z`. Nothing is downloaded, no file of the project changes, and no command contained in the value runs.
- The owner launches the workflow with such a `ref`: the run fails at its Check step with that message. No update branch, pull request or `factory-update` issue is created or refreshed.
- An actor other than the repository owner launches the workflow by hand: its job is skipped; nothing is checked, pushed, opened or commented.

## Requirements

- **FR-UPDATEREF-001**: `factory update` and `factory update --check` accept as `--ref` exactly a release tag: `v`, then three dot-separated groups of one or more decimal digits, with nothing before or after.
- **FR-UPDATEREF-002**: Without `--ref`, and from a manual workflow run with an empty `ref`, the update works on the latest release, as today.
- **FR-UPDATEREF-003**: Any other `--ref` value (including a missing `v`, fewer or more than three groups, a pre-release or other suffix, leading or trailing spaces, quotes and shell metacharacters) makes `factory update` and `factory update --check` exit with a non-zero status and print an error that contains the value received and the expected format `vX.Y.Z`; they download nothing, change no file and run no command contained in the value.
- **FR-UPDATEREF-004**: A manual run of the `factory-update` workflow with a `ref` rejected by FR-UPDATEREF-003 fails at its Check step with that error, and creates or refreshes no update branch, pull request or `factory-update` issue; no command contained in the value runs.
- **FR-UPDATEREF-005**: A manual run of the `factory-update` workflow launched by an actor other than the repository owner is skipped (its job does not run). Manual runs by the owner and the daily scheduled run behave as today, subject to FR-UPDATEREF-003/004.
- **FR-UPDATEREF-006**: No workflow input and no repository variable appears as a `${{ … }}` expression inside a `run:` block of `templates/github/workflows/factory-update.yml`; they reach the steps' commands as data (environment), so their value is used verbatim and never alters the commands run.
- **FR-UPDATEREF-007**: An offline automated test in `tests/` fails when a `${{ … }}` expression of an input (`inputs.…`, `github.event.inputs.…`) or a repository variable (`vars.…`) appears inside a `run:` block of `templates/github/workflows/factory-update.yml`.
- **FR-UPDATEREF-008**: With `FACTORY_GIT_NAME` = `O'Brien "x"` (and any `FACTORY_GIT_EMAIL`), the update commit's author name and email are exactly those values.
- **FR-UPDATEREF-009**: `core/docs/UPDATING.md` says that only the repository owner can launch `factory-update` by hand and that `ref` (and `factory update --ref`) must be a release tag `vX.Y.Z` or empty for the latest release; `docs/SECURITY.md` says that workflow inputs and repository variables are passed to the workflows' scripts as data, never as shell code, and that manual runs of `factory-update` are owner-only; a `changelog.d/` fragment says: "`factory update --ref` and the factory-update workflow accept only a release tag `vX.Y.Z` (or nothing for the latest release); the workflow passes its input and variables as data and runs by hand only for the repository owner."

## Acceptance criteria

- `factory update --check --ref v0.8.2` → accepted; reports the version state as today.
- `factory update --check` (no `--ref`) → the latest release, as today.
- `--ref v1.2`, `--ref 1.2.3`, `--ref v1.2.3-rc1`, `--ref 'v1.2.3 '` → non-zero exit, error containing the value and `vX.Y.Z`, nothing downloaded or changed.
- `--ref 'v1.2.3; touch /tmp/pwned'`, `--ref '$(id)'`, ``--ref '`id`'``, `--ref "v1.2.3' && echo x '"` → rejected with that error, and no command runs (no file `/tmp/pwned` is created, nothing is echoed by the value).
- Manual workflow run by the owner with `ref` = `bad tag` → fails at Check with the format message; no update branch, pull request or issue.
- Manual workflow run by an actor who is not the repository owner → job skipped.
- `FACTORY_GIT_NAME` = `O'Brien "x"` → the update commit's author name is exactly `O'Brien "x"`; the step's script is the same as with any other name.
- A `run:` block of `templates/github/workflows/factory-update.yml` containing `${{ inputs.ref }}` or `${{ vars.FACTORY_UPDATES }}` → the offline check fails; the delivered file passes it.

# UC-UPDATEREF-003 The owner launches the update workflow by hand

**Covers:** FR-UPDATEREF-002, FR-UPDATEREF-004, FR-UPDATEREF-005

## Actor

Owner.

## Preconditions

- The project has the `factory-update` workflow installed.

## Main flow

1. In Actions, the owner opens factory-update and chooses Run workflow with `ref` empty.
2. The Check step checks the latest release and the run behaves as the daily run does.
3. The owner runs it again with `ref` = `v0.8.2`.
4. The workflow checks and updates to that release, as today.

## Alternative and error flows

- **E1, malformed ref:** the owner runs it with `ref` = `bad tag`. The Check step fails with the error that names the value and the format `vX.Y.Z`. No update branch, pull request or `factory-update` issue is created or refreshed, and no command in the value runs.
- **E2, another actor:** an actor who is not the repository owner launches it by hand. The job is skipped: nothing is checked, pushed, opened or commented.
- **A1, the daily scheduled run:** it is unchanged and is not subject to the owner-only rule.

## Postconditions

- Only the latest release or the named release is checked or updated; a rejected ref or a non-owner launch changes nothing.

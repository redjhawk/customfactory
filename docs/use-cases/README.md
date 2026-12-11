# Use cases

## Folder command rules

Specification: `docs/specifications/folder-command-rules/functional.md`

- [UC-FOLDERRULE-001](folder-command-rules/UC-FOLDERRULE-001-update-rewrites-folder-command-rules.md): `factory update` rewrites folder command rules and lists them (FR-FOLDERRULE-001 to 007)
- [UC-FOLDERRULE-002](folder-command-rules/UC-FOLDERRULE-002-preview-rewrite-with-dry-run.md): preview the rewrite with `--dry-run` (FR-FOLDERRULE-008)
- [UC-FOLDERRULE-003](folder-command-rules/UC-FOLDERRULE-003-doctor-warns-about-folder-command-rules.md): `factory doctor` warns about folder command rules (FR-FOLDERRULE-009 to 011)
- [UC-FOLDERRULE-004](folder-command-rules/UC-FOLDERRULE-004-grant-a-folder-of-scripts-from-the-documentation.md): grant a folder of scripts by following the documentation (FR-FOLDERRULE-012 to 015)

## Sandbox placeholders

Specification: `docs/specifications/sandbox-placeholders/functional.md`

- [UC-PLACEHOLDER-001](sandbox-placeholders/UC-PLACEHOLDER-001-stage-ends-with-sandbox-placeholders.md): stage ends with sandbox placeholders in the worktree (FR-PLACEHOLDER-001 to 004, 008 to 010)
- [UC-PLACEHOLDER-002](sandbox-placeholders/UC-PLACEHOLDER-002-real-files-that-look-like-placeholders.md): real files the agent leaves are committed as before (FR-PLACEHOLDER-005 to 007)

## Run log groups

Specification: `docs/specifications/run-log-groups/functional.md`

- [UC-LOGGROUP-001](run-log-groups/UC-LOGGROUP-001-read-one-stage-in-actions-log.md): read one stage of a run in the Actions log (FR-LOGGROUP-001 to 003, 007, 011)
- [UC-LOGGROUP-002](run-log-groups/UC-LOGGROUP-002-retried-stage-and-later-rounds.md): find a retried stage or a later round (FR-LOGGROUP-004 to 006, 008)
- [UC-LOGGROUP-003](run-log-groups/UC-LOGGROUP-003-lines-between-stages-and-why-a-run-stopped.md): see what was printed between stages and why a run stopped (FR-LOGGROUP-009 to 011)
- [UC-LOGGROUP-004](run-log-groups/UC-LOGGROUP-004-local-run-stage-headers.md): read stage headers in a local run (FR-LOGGROUP-012)

## Progress comment

Specification: `docs/specifications/progress-comment/functional.md`

- [UC-PROGRESS-001](progress-comment/UC-PROGRESS-001-follow-a-change-from-its-issue.md): follow a change from its issue (FR-PROGRESS-001 to 007, 012, 018)
- [UC-PROGRESS-002](progress-comment/UC-PROGRESS-002-find-why-a-run-stopped.md): find why a run stopped from the issue (FR-PROGRESS-008 to 011)
- [UC-PROGRESS-003](progress-comment/UC-PROGRESS-003-relaunched-run-keeps-the-comment-and-links.md): a relaunched run edits the same comment and keeps earlier links (FR-PROGRESS-002, 013)
- [UC-PROGRESS-004](progress-comment/UC-PROGRESS-004-change-goes-back-to-an-earlier-stage.md): the change goes back to an earlier stage (FR-PROGRESS-014)
- [UC-PROGRESS-005](progress-comment/UC-PROGRESS-005-local-run-and-comment-update-failure.md): local runs and a comment that cannot be updated (FR-PROGRESS-015 to 017)

## Run summary

Specification: `docs/specifications/run-summary/functional.md`

- [UC-RUNSUMMARY-001](run-summary/UC-RUNSUMMARY-001-read-the-stage-table-of-a-run.md): read the stage table on the summary page of a run (FR-RUNSUMMARY-001 to 005, 012)
- [UC-RUNSUMMARY-002](run-summary/UC-RUNSUMMARY-002-crash-empty-run-and-summary-failure.md): a crashed run, an empty run, a local run and a summary that cannot be written (FR-RUNSUMMARY-006 to 009, 011)
- [UC-RUNSUMMARY-003](run-summary/UC-RUNSUMMARY-003-see-stage-durations-in-the-progress-comment.md): see the duration of each finished stage in the progress comment (FR-RUNSUMMARY-010, 011)

## Setup

- [UC-SETUP-001](setup/UC-SETUP-001-prepare-runner-flat-configuration.md): prepare the runner for a flat configuration (FR-SETUP-001)
- [UC-SETUP-002](setup/UC-SETUP-002-prepare-runner-for-all-components.md): prepare the runner for every declared component (FR-SETUP-002 to 006)
- [UC-SETUP-003](setup/UC-SETUP-003-component-setup-fails-or-config-invalid.md): setup stops on a failing component or an invalid declaration (FR-SETUP-007, 008)

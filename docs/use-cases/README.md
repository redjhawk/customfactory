# Use cases

## Testing rules

Specification: `docs/specifications/testing-rules/functional.md`

- [UC-TESTRULES-001](testing-rules/UC-TESTRULES-001-tests-prepare-their-own-data.md): each test prepares its own data (FR-TESTRULES-001, 003, 004)
- [UC-TESTRULES-002](testing-rules/UC-TESTRULES-002-test-the-entry-not-the-latest.md): test the entry the test is about, not the latest (FR-TESTRULES-002 to 004)
- [UC-TESTRULES-003](testing-rules/UC-TESTRULES-003-evaluation-shows-the-rules-applied.md): the skill's evaluation shows a test author applying the rules (FR-TESTRULES-004 to 007)
- [UC-TESTRULES-004](testing-rules/UC-TESTRULES-004-project-gets-the-updated-skill.md): a project gets the skill with both rules (FR-TESTRULES-008, 009)

## Pull request checks

Specification: `docs/specifications/pr-checks/functional.md`

- [UC-CHECKS-001](pr-checks/UC-CHECKS-001-real-check-failure-returns-to-implementation.md): a real check failure returns the change to implementation (FR-CHECKS-010 to 012, 014)
- [UC-CHECKS-002](pr-checks/UC-CHECKS-002-cancelled-check-is-re-run.md): a cancelled check is re-run (FR-CHECKS-001 to 003, 012, 013)
- [UC-CHECKS-003](pr-checks/UC-CHECKS-003-usage-limited-check-waits-for-reset.md): a usage-limited check stops the run until the reset (FR-CHECKS-004 to 007, 012, 013)
- [UC-CHECKS-004](pr-checks/UC-CHECKS-004-failed-check-with-unreadable-log.md): a failed check with an unreadable log stops for the owner (FR-CHECKS-008, 009, 012)

## Supervisor queue priority

Specification: `docs/specifications/supervisor-queue-priority/functional.md`

- [UC-QUEUEPRIO-001](supervisor-queue-priority/UC-QUEUEPRIO-001-priority-label-orders-the-queue.md): one priority label on a request orders the queue (FR-QUEUEPRIO-001, 009, 011 to 013, 015, 017)
- [UC-QUEUEPRIO-002](supervisor-queue-priority/UC-QUEUEPRIO-002-request-without-a-launchable-priority.md): a request without a launchable priority launches nothing (FR-QUEUEPRIO-002 to 004, 007, 010, 014)
- [UC-QUEUEPRIO-003](supervisor-queue-priority/UC-QUEUEPRIO-003-priority-label-on-an-issue-that-is-not-a-request.md): a priority label on an issue that is not a request is ignored (FR-QUEUEPRIO-005)
- [UC-QUEUEPRIO-004](supervisor-queue-priority/UC-QUEUEPRIO-004-hold-one-use-case-of-a-request.md): set one use case aside with `factory-hold` (FR-QUEUEPRIO-006, 007, 010)
- [UC-QUEUEPRIO-005](supervisor-queue-priority/UC-QUEUEPRIO-005-request-in-the-factory-keeps-the-focus.md): a request with an issue in the factory keeps the focus (FR-QUEUEPRIO-008, 010, 014)
- [UC-QUEUEPRIO-006](supervisor-queue-priority/UC-QUEUEPRIO-006-preview-the-queue-with-dry-run.md): preview the queue with `factory supervise --dry-run` (FR-QUEUEPRIO-007, 015, 016)
- [UC-QUEUEPRIO-007](supervisor-queue-priority/UC-QUEUEPRIO-007-learn-the-priority-rules-from-the-documentation.md): learn the priority rules from the documentation (FR-QUEUEPRIO-017, 018)

## Folder command rules

Specification: `docs/specifications/folder-command-rules/functional.md`

- [UC-FOLDERRULE-001](folder-command-rules/UC-FOLDERRULE-001-update-rewrites-folder-command-rules.md): `factory update` rewrites folder command rules and lists them (FR-FOLDERRULE-001 to 007)
- [UC-FOLDERRULE-002](folder-command-rules/UC-FOLDERRULE-002-preview-rewrite-with-dry-run.md): preview the rewrite with `--dry-run` (FR-FOLDERRULE-008)
- [UC-FOLDERRULE-003](folder-command-rules/UC-FOLDERRULE-003-doctor-warns-about-folder-command-rules.md): `factory doctor` warns about folder command rules (FR-FOLDERRULE-009 to 011)
- [UC-FOLDERRULE-004](folder-command-rules/UC-FOLDERRULE-004-grant-a-folder-of-scripts-from-the-documentation.md): grant a folder of scripts by following the documentation (FR-FOLDERRULE-012 to 015)
- [UC-FOLDERRULE-005](folder-command-rules/UC-FOLDERRULE-005-release-without-repeating-the-folder-rules-entry.md): release a later version without repeating the folder command rules entry (FR-FOLDERRULE-015, 016)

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
- [UC-RUNSUMMARY-004](run-summary/UC-RUNSUMMARY-004-slow-before-hook-does-not-inflate-first-attempt-duration.md): a slow before hook does not inflate the duration of a first attempt (FR-RUNSUMMARY-004, 013)

## Setup

- [UC-SETUP-001](setup/UC-SETUP-001-prepare-runner-flat-configuration.md): prepare the runner for a flat configuration (FR-SETUP-001)
- [UC-SETUP-002](setup/UC-SETUP-002-prepare-runner-for-all-components.md): prepare the runner for every declared component (FR-SETUP-002 to 006)
- [UC-SETUP-003](setup/UC-SETUP-003-component-setup-fails-or-config-invalid.md): setup stops on a failing component or an invalid declaration (FR-SETUP-007, 008)
- [UC-SETUP-004](setup/UC-SETUP-004-learn-from-the-monorepo-guide-when-component-setup-runs.md): learn from the monorepo guide when component setup runs (FR-SETUP-009)

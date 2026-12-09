# Use cases

## Pull request checks

Specification: `docs/specifications/pr-checks/functional.md`

- [UC-CHECKS-001](pr-checks/UC-CHECKS-001-real-check-failure-returns-to-implementation.md): a real check failure returns the change to implementation (FR-CHECKS-010 to 012, 014)
- [UC-CHECKS-002](pr-checks/UC-CHECKS-002-cancelled-check-is-re-run.md): a cancelled check is re-run (FR-CHECKS-001 to 003, 012, 013)
- [UC-CHECKS-003](pr-checks/UC-CHECKS-003-usage-limited-check-waits-for-reset.md): a usage-limited check stops the run until the reset (FR-CHECKS-004 to 007, 012, 013)
- [UC-CHECKS-004](pr-checks/UC-CHECKS-004-failed-check-with-unreadable-log.md): a failed check with an unreadable log stops for the owner (FR-CHECKS-008, 009, 012)

## Sandbox placeholders

Specification: `docs/specifications/sandbox-placeholders/functional.md`

- [UC-PLACEHOLDER-001](sandbox-placeholders/UC-PLACEHOLDER-001-stage-ends-with-sandbox-placeholders.md): stage ends with sandbox placeholders in the worktree (FR-PLACEHOLDER-001 to 004, 008 to 010)
- [UC-PLACEHOLDER-002](sandbox-placeholders/UC-PLACEHOLDER-002-real-files-that-look-like-placeholders.md): real files the agent leaves are committed as before (FR-PLACEHOLDER-005 to 007)

## Setup

- [UC-SETUP-001](setup/UC-SETUP-001-prepare-runner-flat-configuration.md): prepare the runner for a flat configuration (FR-SETUP-001)
- [UC-SETUP-002](setup/UC-SETUP-002-prepare-runner-for-all-components.md): prepare the runner for every declared component (FR-SETUP-002 to 006)
- [UC-SETUP-003](setup/UC-SETUP-003-component-setup-fails-or-config-invalid.md): setup stops on a failing component or an invalid declaration (FR-SETUP-007, 008)

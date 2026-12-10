# Functional specifications

- [Progress comment](specifications/progress-comment/functional.md): one comment on each issue in the factory lists the stages of its change, their states and links to their logs, edited and never repeated (FR-PROGRESS).
- [Run log groups](specifications/run-log-groups/functional.md): a factory run's log shows one collapsible group per stage attempt in GitHub Actions, and a header line per attempt locally (FR-LOGGROUP).
- [Sandbox placeholders](specifications/sandbox-placeholders/functional.md): empty read-only files the stage agents' sandbox leaves in the worktree are never committed or counted as changes.
- [setup](specifications/setup/functional.md): `factory setup` prepares the runner, every declared component in a monorepo (FR-SETUP).

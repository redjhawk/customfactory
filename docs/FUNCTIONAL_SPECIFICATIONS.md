# Functional specifications

- [Sandbox placeholders](specifications/sandbox-placeholders/functional.md): empty read-only files the stage agents' sandbox leaves in the worktree are never committed or counted as changes.
- [Pull request checks](specifications/pr-checks/functional.md): only a real failure of a CI check returns the change to implementation; cancelled, usage-limited and unreadable checks are re-run or stop the run (FR-CHECKS).
- [setup](specifications/setup/functional.md): `factory setup` prepares the runner, every declared component in a monorepo (FR-SETUP).

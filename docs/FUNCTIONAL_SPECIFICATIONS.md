# Functional specifications

- [Progress comment](specifications/progress-comment/functional.md): one comment on each issue in the factory lists the stages of its change, their states and links to their logs, edited and never repeated (FR-PROGRESS).
- [Run summary](specifications/run-summary/functional.md): a factory run's Actions summary page lists every stage attempt it executed with its result, duration and log link; the progress comment shows each finished stage's duration (FR-RUNSUMMARY).
- [Folder command rules](specifications/folder-command-rules/functional.md): `factory update` rewrites `Bash(<prefix>/:*)` rules in `.factory/config.sh` as `Bash(<prefix>/*)` and lists them; `factory doctor` warns about any left (FR-FOLDERRULE).
- [Run log groups](specifications/run-log-groups/functional.md): a factory run's log shows one collapsible group per stage attempt in GitHub Actions, and a header line per attempt locally (FR-LOGGROUP).
- [Sandbox placeholders](specifications/sandbox-placeholders/functional.md): empty read-only files the stage agents' sandbox leaves in the worktree are never committed or counted as changes.
- [Pull request checks](specifications/pr-checks/functional.md): only a real failure of a CI check returns the change to implementation; cancelled, usage-limited and unreadable checks are re-run or stop the run (FR-CHECKS).
- [Supervisor queue priority](specifications/supervisor-queue-priority/functional.md): the supervisor launches only use cases of requests labelled `priority:must`/`should`/`could`, in that order, with the request in focus chosen by priority, and lists every exclusion's reason (FR-QUEUEPRIO).
- [Testing rules](specifications/testing-rules/functional.md): the `factory-testing-rules` skill teaches, for any project, that tests prepare their own data and check the entry they are about, never the latest entry of a growing record, and its evaluation shows it (FR-TESTRULES).
- [setup](specifications/setup/functional.md): `factory setup` prepares the runner, every declared component in a monorepo, and the monorepo guide says so (FR-SETUP).

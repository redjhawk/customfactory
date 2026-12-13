# Glossary

- **Real check failure**: a failed CI check of the pull request whose log is readable and matches no account-limit pattern; the only check result that returns a change to implementation. Avoid: genuine failure, true failure.
- **Usage-limited check**: a failed CI check whose log matches an account-limit pattern (`core/limits.tsv`, `FACTORY_LIMIT_PATTERN`). Avoid: rate-limited check, quota failure.
- **Progress comment**: the one comment the factory keeps, and edits, on an issue to list the stages of its change with their states and links to their stage groups; distinct from the stop comment. Avoid: status comment, tracking comment, progress report.
- **Growing record**: a file or collection that gains entries over time and keeps the old ones (a changelog, a history, a log), so its newest entry changes. Avoid: growing file, append log, latest-entry file.
- **Folder command rule**: a command rule of the form `Bash(<prefix>/:*)`, which matches no command under the folder; its working form is `Bash(<prefix>/*)`. Avoid: broken rule, slash rule, directory permission.
- **Run summary table**: the table a factory run writes on its GitHub Actions summary page, one row per stage attempt that run executed, with its result, stage duration and link to its stage group. Avoid: job summary table, stage table (that is the workflow's table of stages), report.
- **Stage duration**: wall-clock time of one stage attempt, from the start of its agent to the end of its gate; a stage line's duration in the progress comment is the sum over its attempts. Avoid: runtime, elapsed, stage time.
- **Priority**: the MoSCoW level of a request, set by exactly one label `priority:must`, `priority:should`, `priority:could` or `priority:wont`; only requests carry it, their use cases inherit it. Avoid: urgency, rank, importance, `priority:high`/`priority:low`.
- **Request**: an issue labelled `type:request`, the owner's parent issue; the factory develops its sub-issues (its use cases), never the request itself. Avoid: epic, parent ticket, feature issue.
- **Request in focus**: the one request whose use cases the supervisor launches in a pass, chosen by priority then number, kept while it has an issue in the factory. Avoid: current request, active request, focused epic.
- **Round**: one implement → review → triage cycle of a change, counted from 1; round `N` is the work up to and including the `N`-th review and its triage. Avoid: iteration, cycle, pass.
- **Sandbox placeholder**: an untracked, not ignored, 0-byte regular file without owner write permission that the stage agents' sandbox leaves in the worktree for a protected path; never committed. Avoid: stub file, dummy file, sandbox artefact.
- **Stage group**: the part of a run's log that holds one attempt of one stage, named `<stage> · attempt <a> · round <r>`; a collapsible group in GitHub Actions, a `=== … ===` header line locally. Avoid: log section, fold, block.

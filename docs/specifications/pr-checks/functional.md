# Pull request checks that could not run

## Purpose

Before merging, the factory waits for the project's own CI checks on the pull request and returns the change to implementation when one fails. Today it treats every unsuccessful check as a failure of the change: a cancelled check, a check stopped by the account's usage limit, and a failed check whose log it cannot read all go back to implementation, with an empty log in the last case. After the allowed number of returns, the change stops for a human for no fault of its own. The factory must return the change to implementation only for a real failure of the change, with its log, and handle the other cases differently.

## Actors

- **Owner**: watches the issue, answers the factory's stops, can re-run or cancel checks.
- **Factory**: runs the merge stage, reads the pull request's checks, returns the change to implementation or stops the run.
- **Supervisor**: relaunches a run stopped by a usage limit after the reset.

## Definitions

These apply to the checks of the pull request's head commit, once none of them is still running.

- **Cancelled check**: a check that ended as cancelled (or skipped after a cancellation), by a newer push, by the owner or by GitHub.
- **Usage-limited check**: a failed check whose log contains a message matching the account-limit patterns the factory already uses for its stage agents (the factory's built-in patterns plus the project's `FACTORY_LIMIT_PATTERN`).
- **Check with an unreadable log**: a failed check that is not usage-limited and whose log the factory cannot obtain: the check has no link to a job log, fetching the log fails, or the log holds no non-blank line.
- **Real check failure**: a failed check that is none of the above (its log is readable and matches no account-limit pattern).

## Scope

- The checks gate of the merge stage, in every run that pushes (GitHub Actions and local runs with push).

## Exclusions

- Exit codes of a project's own commands inside a check (for example exit code 2 of this repository's `evals/run.sh`): the factory recognises a usage limit only from the message in the check's log.
- Checks that are still running: the existing waiting and timeout behaviour is unchanged.
- Changing the project's CI workflows.

## Behaviour

Once no check of the head commit is still running, the factory decides in this order:

1. **Real check failure**: when at least one check is a real check failure, the change returns to implementation as before, and the blocking findings list the real check failures, each with its name, its link and the end of its log. The number of returns to implementation for failed checks counts as before.
2. **Usage-limited check**: otherwise, when at least one check is usage-limited, the run stops as a usage limit, exactly as a stage agent stopped by the usage limit does: a stop comment on the issue naming the usage-limited checks with their links, the `factory:waiting-limit` label, and the reset time when the log states one. The supervisor relaunches the run after the reset; it resumes at the merge stage, re-runs every failed and cancelled check of the head commit, and waits for them again.
3. **Check with an unreadable log**: otherwise, when at least one failed check has an unreadable log, the run stops for the owner (`factory:needs-input`): the stop comment names each such check, says that its log could not be read, and gives the check's link (or says that it has none) and the link to the factory's run. The next run, started by the owner's answer, reads the checks again.
4. **Cancelled check only**: otherwise, when at least one check is cancelled, the factory re-runs the cancelled checks and waits for them again, then decides again with these rules. When a check it re-ran is cancelled again, the run stops for the owner (`factory:needs-input`) naming the cancelled checks with their links.

Cases 2, 3 and 4 never return the change to implementation, never write the blocking findings for the developer, and never count as a return to implementation for failed checks.

## Failure flows

- The factory cannot start the re-run of a check (permission refused, run no longer available): the run stops for the owner (`factory:needs-input`) naming the check, its link and the reason, without returning to implementation.
- A run relaunched after a usage limit finds its re-run checks usage-limited again: it stops as a usage limit again. After the third consecutive usage-limit stop on the checks of the same head commit, the run stops for the owner (`factory:needs-input`) instead, naming the checks and their links, so that a log that only looks like a usage limit cannot loop forever.

## Requirements

- **FR-CHECKS-001**: A cancelled check never returns the change to implementation.
- **FR-CHECKS-002**: When the only unsuccessful checks are cancelled checks, the factory re-runs them and waits for their new result before deciding again.
- **FR-CHECKS-003**: When a cancelled check that the factory re-ran is cancelled again, the run stops with `factory:needs-input` and a comment naming the cancelled checks with their links.
- **FR-CHECKS-004**: A usage-limited check never returns the change to implementation.
- **FR-CHECKS-005**: When no real check failure exists and at least one check is usage-limited, the run stops with the usage-limit stop used for stage agents: a stop comment with the `usage-limit` reason naming the usage-limited checks and their links, the `factory:waiting-limit` label, and the reset time when the log states one in a form the factory already reads for agents.
- **FR-CHECKS-006**: A run relaunched after a usage-limit stop of the checks resumes at the merge stage, re-runs every failed and cancelled check of the head commit, and waits for them before deciding again.
- **FR-CHECKS-007**: After three consecutive usage-limit stops on the checks of the same head commit, the factory stops the run with `factory:needs-input` instead of a fourth usage-limit stop, naming the checks and their links.
- **FR-CHECKS-008**: A failed check whose log cannot be read (no job link, fetch failure, or no non-blank line) never returns the change to implementation and never puts an empty log in the blocking findings.
- **FR-CHECKS-009**: When no real check failure and no usage-limited check exists and at least one failed check has an unreadable log, the run stops with `factory:needs-input` and a comment that names each such check, states that its log could not be read, and gives the check's link (or states it has none) and the link to the factory's run when there is one.
- **FR-CHECKS-010**: A real check failure returns the change to implementation as before, with blocking findings that contain, for each real check failure, its name, its link and the end of its log.
- **FR-CHECKS-011**: When real check failures and other unsuccessful checks coexist, the change returns to implementation and the blocking findings contain only the real check failures.
- **FR-CHECKS-012**: Cancelled checks, usage-limited checks and checks with an unreadable log do not increase the count of returns to implementation for failed checks.
- **FR-CHECKS-013**: When the factory cannot start the re-run of a check, the run stops with `factory:needs-input` naming the check, its link and the reason, without returning to implementation.
- **FR-CHECKS-014**: When every check passes, or no check exists, the merge stage behaves as before.

## Acceptance criteria

- A pull request whose only unsuccessful check is cancelled: the factory re-runs it; when it then passes, the merge stage continues; the change never goes back to implementation.
- A pull request whose failed check's log contains `You've hit your 5-hour limit · resets 4:40pm (UTC)`: the run stops with `factory:waiting-limit`, a usage-limit stop comment carrying the reset time, and the change stays at the merge stage; the relaunched run re-runs the check.
- A pull request whose failed check's log is empty or cannot be fetched: the run stops with `factory:needs-input`, the comment says the log could not be read and links the check; no blocking findings are written and the change stays at the merge stage.
- A pull request whose failed check's log shows a failing test: the change returns to implementation with that log in the blocking findings, as before.

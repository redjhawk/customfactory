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
- **Log fetch attempt**: one request by the factory for the log of a failed check that has a link to a job log. An attempt fails when the request returns an error or when the log it returns holds no non-blank line.
- **Fetch error**: what GitHub or `gh` answered to a failed log fetch attempt, trimmed to one line (for example `HTTP 403: Resource not accessible by personal access token`); for an attempt that returned a log with no non-blank line, the fetch error is "the log was empty".
- **Check with an unreadable log**: a failed check that is not usage-limited and whose log the factory cannot obtain: the check has no link to a job log, or every log fetch attempt for it failed.
- **Real check failure**: a failed check that is none of the above (its log is readable and matches no account-limit pattern).

## Scope

- The checks gate of the merge stage, in every run that pushes (GitHub Actions and local runs with push).

## Exclusions

- Exit codes of a project's own commands inside a check (for example exit code 2 of this repository's `evals/run.sh`): the factory recognises a usage limit only from the message in the check's log.
- Checks that are still running: the existing waiting and timeout behaviour is unchanged.
- Changing the project's CI workflows.

## Behaviour

Once no check of the head commit is still running, the factory fetches the log of each failed check that has a job link. When a log fetch attempt fails, the factory writes a line to the run's log naming the check, the attempt number and the fetch error, waits, and tries again, with a longer pause before each new attempt. With the default settings it makes four attempts and stops at the first one that succeeds; the pauses for one check add up to at most five minutes. A check whose later attempt succeeds is classified from that log like any other check, and nothing the owner reads mentions its failed attempts. A failed check without a job link is never fetched.

The project can tune the attempts with two optional settings: `FACTORY_LOG_ATTEMPTS`, the number of attempts (default 4), and `FACTORY_LOG_PAUSE`, the first pause in seconds (default 10, doubled after each attempt). A value the factory cannot use falls back to the default, so a mistyped setting never prevents the fetch: for the attempts, anything but a whole number of 1 or more (0 and negative numbers included); for the pause, anything but a whole number of 0 or more. A project may set 1 or 2 attempts on purpose to make fewer retries (1 means no retry). Whatever the settings, the pauses for one check never add up to more than five minutes: when the next pause would bring the total past 300 seconds, the factory shortens it to what is left of the 300 seconds, makes that attempt, and then makes no further attempt for that check, even when the configured number of attempts is not reached.

The factory then decides in this order:

1. **Real check failure**: when at least one check is a real check failure, the change returns to implementation as before, and the blocking findings list the real check failures, each with its name, its link and the end of its log. The number of returns to implementation for failed checks counts as before.
2. **Usage-limited check**: otherwise, when at least one check is usage-limited, the run stops as a usage limit, exactly as a stage agent stopped by the usage limit does: a stop comment on the issue naming the usage-limited checks with their links, the `factory:waiting-limit` label, and the reset time when the log states one. The supervisor relaunches the run after the reset; it resumes at the merge stage, re-runs every failed and cancelled check of the head commit, and waits for them again.
3. **Check with an unreadable log**: otherwise, when at least one failed check has an unreadable log, the run stops for the owner (`factory:needs-input`): the stop comment names each such check, says that its log could not be read, and gives the check's link and the fetch error of its last attempt (or says that it has no link) and the link to the factory's run. The next run, started by the owner's answer, reads the checks again.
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
- **FR-CHECKS-008**: A failed check whose log cannot be read (no job link, or every log fetch attempt failed with an error or no non-blank line) never returns the change to implementation and never puts an empty log in the blocking findings.
- **FR-CHECKS-009**: When no real check failure and no usage-limited check exists and at least one failed check has an unreadable log, the run stops with `factory:needs-input` and a comment that names each such check, states that its log could not be read, and gives the check's link (or states it has none) and the link to the factory's run when there is one.
- **FR-CHECKS-010**: A real check failure returns the change to implementation as before, with blocking findings that contain, for each real check failure, its name, its link and the end of its log.
- **FR-CHECKS-011**: When real check failures and other unsuccessful checks coexist, the change returns to implementation and the blocking findings contain only the real check failures.
- **FR-CHECKS-012**: Cancelled checks, usage-limited checks and checks with an unreadable log do not increase the count of returns to implementation for failed checks.
- **FR-CHECKS-013**: When the factory cannot start the re-run of a check, the run stops with `factory:needs-input` naming the check, its link and the reason, without returning to implementation.
- **FR-CHECKS-014**: When every check passes, or no check exists, the merge stage behaves as before.
- **FR-CHECKS-015**: With `FACTORY_LOG_ATTEMPTS` unset (or falling back to its default), when a log fetch attempt for a failed check with a job link fails (error, or no non-blank line), the factory tries again, up to at least three attempts in total, with each pause longer than the previous one (when the first pause is more than 0); it stops trying at the first attempt that succeeds. With `FACTORY_LOG_ATTEMPTS` set to a whole number of 1 or more, the factory makes at most that number of attempts, within the bound of FR-CHECKS-027.
- **FR-CHECKS-016**: The pauses between the log fetch attempts for one check add up to at most five minutes.
- **FR-CHECKS-017**: A failed check whose log is obtained by a later attempt is classified from that log exactly like a check whose first attempt succeeded (real check failure, usage-limited check), and no stop comment or blocking finding mentions its failed attempts.
- **FR-CHECKS-018**: A failed check is a check with an unreadable log only when it has no job link or when its last log fetch attempt failed.
- **FR-CHECKS-019**: In the stop comment of FR-CHECKS-009, the line of each check with an unreadable log that has a job link contains the check's link and the fetch error of its last attempt: GitHub's or `gh`'s answer on one line, or "the log was empty" when the attempt returned a log with no non-blank line.
- **FR-CHECKS-020**: A failed check without a job link gets no log fetch attempt; its line in the stop comment states that it has no link, as before.
- **FR-CHECKS-021**: The run's log has one line for each failed log fetch attempt, naming the check, the attempt number and the fetch error.
- **FR-CHECKS-022**: `docs/OPERATING.md`, in its section on a check the factory could not read, says that the stop comment gives the fetch error and how to read common ones: a 403 points at the Actions permission of `FACTORY_TOKEN`, a 5xx or an empty log points at GitHub; in each case the owner re-runs the check and comments. The merge stage row of `core/docs/WORKFLOW.md` says that a failed check's log is fetched with retries and that an unreadable one is reported with its fetch error.
- **FR-CHECKS-023**: When `FACTORY_LOG_PAUSE` is set to a value that is not a whole number of seconds of 0 or more (for example `abc`, `1.5`, `-3`, or empty), the factory behaves exactly as when it is unset: the first pause is 10 seconds. A value of 0 or more is used as the first pause.
- **FR-CHECKS-024**: When `FACTORY_LOG_ATTEMPTS` is set to a value that is not a whole number of 1 or more (for example `abc`, `2.5`, empty, `0` or `-2`), the factory behaves exactly as when it is unset: 4 attempts. In no case does a value of `FACTORY_LOG_ATTEMPTS` or `FACTORY_LOG_PAUSE` leave a failed check with a job link without a log fetch attempt.
- **FR-CHECKS-025**: FR-CHECKS-016 holds for every value of `FACTORY_LOG_ATTEMPTS` and `FACTORY_LOG_PAUSE`: with large values (for example `FACTORY_LOG_PAUSE=60`, or `FACTORY_LOG_ATTEMPTS=50`), the pauses between the attempts for one check still add up to at most 300 seconds.
- **FR-CHECKS-026**: The upgrade note of this change in `changelog.d/` and the merge stage row of `core/docs/WORKFLOW.md` say that an invalid value of `FACTORY_LOG_ATTEMPTS` (including 0 and negative numbers) or `FACTORY_LOG_PAUSE` falls back to its default, that 1 or 2 attempts are allowed, and that the pauses for one check never pass five minutes (the last pause is shortened to what is left and no attempt follows it).
- **FR-CHECKS-027**: When the next pause before a log fetch attempt would bring the total of the pauses for one check past 300 seconds, the factory shortens that pause to what is left of the 300 seconds, makes that attempt, and makes no further attempt for that check, even when fewer attempts than `FACTORY_LOG_ATTEMPTS` were made. For example, with `FACTORY_LOG_PAUSE=60` and the default 4 attempts, the pauses are 60, 120 and 120 seconds (300 in total) and the fourth attempt is made; with `FACTORY_LOG_PAUSE=10` and `FACTORY_LOG_ATTEMPTS=50`, the pauses are 10, 20, 40, 80 and 150 seconds and the sixth attempt is the last.
- **FR-CHECKS-028**: `FACTORY_LOG_ATTEMPTS=1` makes exactly one log fetch attempt per failed check with a job link (no retry, no pause), and `FACTORY_LOG_ATTEMPTS=2` at most two; when it fails, the check is reported with the fetch error of that last attempt as in FR-CHECKS-019.

## Acceptance criteria

- A pull request whose only unsuccessful check is cancelled: the factory re-runs it; when it then passes, the merge stage continues; the change never goes back to implementation.
- A pull request whose failed check's log contains `You've hit your 5-hour limit · resets 4:40pm (UTC)`: the run stops with `factory:waiting-limit`, a usage-limit stop comment carrying the reset time, and the change stays at the merge stage; the relaunched run re-runs the check.
- A pull request whose failed check's log is empty or cannot be fetched at every attempt: the run stops with `factory:needs-input`, the comment says the log could not be read, links the check and gives the fetch error of the last attempt; no blocking findings are written and the change stays at the merge stage.
- The log fetch fails twice with `HTTP 502` and the third attempt returns a log with a usage-limit message: the run stops with the `usage-limit` reason and `factory:waiting-limit`, not with `checks`; the run's log has two failed-attempt lines with `HTTP 502`.
- Every log fetch attempt fails with `HTTP 403: Resource not accessible by personal access token`: the run stops with `factory:needs-input` (reason `checks`) and the comment line of that check contains this error and the check's link.
- Every log fetch attempt returns an empty log: the comment line of that check says the log was empty.
- A failed check without a job link: no log fetch attempt is made; the comment says the check has no link.
- A pull request whose failed check's log shows a failing test: the change returns to implementation with that log in the blocking findings, as before.
- `FACTORY_LOG_ATTEMPTS=abc` or `FACTORY_LOG_PAUSE=abc`, and every log fetch attempt fails with `HTTP 502`: the run's log has four failed-attempt lines with `HTTP 502` (the pauses those of the defaults), and the stop comment gives `HTTP 502`, never "the log was empty".
- `FACTORY_LOG_ATTEMPTS=0` or `FACTORY_LOG_ATTEMPTS=-2`, and every log fetch attempt fails with `HTTP 502`: four failed-attempt lines, as with the default.
- `FACTORY_LOG_ATTEMPTS=1` and the log fetch fails with `HTTP 403`: one failed-attempt line, no pause, and the stop comment gives `HTTP 403`.
- `FACTORY_LOG_PAUSE=60` and every log fetch attempt fails: four attempts are made, after pauses of 60, 120 and 120 seconds (300 in total).
- `FACTORY_LOG_ATTEMPTS=50` and every log fetch attempt fails: six attempts are made, after pauses of 10, 20, 40, 80 and 150 seconds (300 in total).

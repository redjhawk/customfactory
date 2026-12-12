# UC-CHECKS-003 A usage-limited check stops the run until the reset

**Covers:** FR-CHECKS-004, FR-CHECKS-005, FR-CHECKS-006, FR-CHECKS-007, FR-CHECKS-012, FR-CHECKS-013

## Actor

Factory at the checks gate of the merge stage; supervisor; owner.

## Preconditions

- No check of the head commit is still running.
- No real check failure exists.
- At least one failed check has a log matching an account-limit pattern (built-in or `FACTORY_LIMIT_PATTERN`), for example `You've hit your 5-hour limit · resets 4:40pm (UTC)`.

## Main flow

1. The factory stops the run as a usage limit, like a stage agent stopped by the limit: a stop comment with the `usage-limit` reason on the issue, naming the usage-limited checks with their links, and the `factory:waiting-limit` label. The comment carries the reset time when the log states one in a form the factory reads.
2. After the reset, the supervisor relaunches the run.
3. The run resumes at the merge stage, re-runs every failed and cancelled check of the head commit and waits for them.
4. The factory decides again with the usual rules.

## Alternative and error flows

- **A1, the re-run checks are usage-limited again:** the run stops as a usage limit again (back to step 1).
- **A2, third consecutive usage-limit stop on the checks of the same head commit:** the run stops with `factory:needs-input` instead, naming the checks and their links.
- **A3, the re-run cannot be started:** the run stops with `factory:needs-input` naming the check, its link and the reason.
- **A4, a real check failure exists beside the usage-limited check:** see UC-CHECKS-001.

## Postconditions

- The change never went back to implementation because of a usage-limited check; no blocking findings were written; the count of returns for failed checks is unchanged.

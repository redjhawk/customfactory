# UC-CHECKS-006 The stop comment shows why a check's log could not be fetched

**Covers:** FR-CHECKS-018, FR-CHECKS-019, FR-CHECKS-020, FR-CHECKS-021

## Actor

Factory at the checks gate of the merge stage; owner.

## Preconditions

- No check of the head commit is still running.
- No real check failure and no usage-limited check exists.
- A failed check has a job link and every log fetch attempt for it failed, or a failed check has no job link.

## Main flow

1. The factory tries every allowed attempt for each such check with a job link (UC-CHECKS-005), writing one line per failed attempt to the run's log.
2. The last attempt fails; only now the check counts as having an unreadable log.
3. The factory stops the run with `factory:needs-input`.
4. The stop comment has one line per such check with its name and link, and the error of the last attempt on one line, for example `HTTP 403: Resource not accessible by personal access token`.
5. The owner reads the error, fixes its cause or re-runs the check, and answers on the issue; the run started by the answer reads the checks again.

## Alternative and error flows

- **A1, the last attempt returned a log with no non-blank line:** the line says "the log was empty" instead of an error.
- **A2, the check has no job link:** no fetch is tried; its line states that it has no link, as before.
- **A3, a real check failure or a usage-limited check exists beside it:** see UC-CHECKS-001 and UC-CHECKS-003; the unreadable check is not in the findings.

## Postconditions

- The change stays at the merge stage; no blocking findings were written, none with an empty log; the count of returns for failed checks is unchanged.
- The comment and the run's log together show which check failed, its link and the error of each attempt.

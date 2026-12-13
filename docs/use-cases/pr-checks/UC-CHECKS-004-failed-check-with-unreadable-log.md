# UC-CHECKS-004 A failed check with an unreadable log stops for the owner

**Covers:** FR-CHECKS-008, FR-CHECKS-009, FR-CHECKS-012

## Actor

Factory at the checks gate of the merge stage; owner.

## Preconditions

- No check of the head commit is still running.
- No real check failure and no usage-limited check exists.
- At least one failed check has an unreadable log: no link to a job log, fetching the log fails, or the log holds no non-blank line.

## Main flow

1. The factory stops the run with `factory:needs-input`.
2. The stop comment names each such check, states that its log could not be read, gives the check's link (or states it has none) and the link to the factory's run when there is one.
3. The owner inspects the check, re-runs it or answers on the issue.
4. The run started by the answer reads the checks again.

## Alternative and error flows

- **A1, a real check failure exists beside it:** see UC-CHECKS-001; the unreadable check is not in the findings.
- **A2, a usage-limited check exists beside it:** see UC-CHECKS-003.

## Postconditions

- The change stays at the merge stage; no blocking findings were written, none with an empty log; the count of returns for failed checks is unchanged.

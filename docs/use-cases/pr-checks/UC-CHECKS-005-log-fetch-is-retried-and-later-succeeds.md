# UC-CHECKS-005 A failed log fetch is retried and a later attempt gets the log

**Covers:** FR-CHECKS-015, FR-CHECKS-016, FR-CHECKS-017, FR-CHECKS-021

## Actor

Factory at the checks gate of the merge stage; owner (reads the run's log).

## Preconditions

- No check of the head commit is still running.
- A failed check has a job link.
- The first log fetch attempt for it fails (an error, or a log with no non-blank line) and a later attempt returns a log.

## Main flow

1. The factory fetches the log of the failed check and the attempt fails.
2. The factory writes one line to the run's log naming the check, the attempt number and the fetch error.
3. The factory waits, then tries again; each pause is longer than the previous one and the pauses of one check add up to at most five minutes.
4. A later attempt returns a log; the factory stops trying.
5. The factory classifies the check from that log as for any readable check: a usage-limited check stops the run with `factory:waiting-limit` until the reset and is then re-run (UC-CHECKS-003); a real failure returns the change to implementation (UC-CHECKS-001).
6. No stop comment and no blocking finding mentions the failed attempts.

## Alternative and error flows

- **A1, two fetches fail with `HTTP 502`, the third returns a usage-limit message:** the run stops with `usage-limit` (`factory:waiting-limit`), not with `checks`; the run's log has two attempt lines.
- **A2, every attempt fails:** see UC-CHECKS-006.
- **A3, the check has no job link:** no fetch is tried; see UC-CHECKS-006.

## Postconditions

- The check is handled as if its first attempt had succeeded; the count of returns for failed checks follows the classification.
- The owner can read each failed attempt in the run's log.

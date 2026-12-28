# UC-CHECKS-009 Large log retry values stay within five minutes

**Covers:** FR-CHECKS-016, FR-CHECKS-025, FR-CHECKS-027

## Actor

Owner of a project that sets large values of `FACTORY_LOG_ATTEMPTS` or `FACTORY_LOG_PAUSE`; factory at the checks gate of the merge stage.

## Preconditions

- `FACTORY_LOG_ATTEMPTS` and `FACTORY_LOG_PAUSE` are valid whole numbers whose pauses would add up to more than 300 seconds (for example `FACTORY_LOG_PAUSE=60`, or `FACTORY_LOG_ATTEMPTS=50`).
- A failed check has a job link, and its log fetch attempts keep failing.

## Main flow

1. The factory fetches the log of the failed check; the attempt fails and it pauses before the next one, each pause longer than the previous one.
2. Before a pause, the factory sees that the pauses so far plus this one would pass 300 seconds.
3. It shortens that pause to what is left of the 300 seconds, waits, and makes that attempt.
4. It makes no further attempt for that check, even when fewer attempts than `FACTORY_LOG_ATTEMPTS` were made.
5. The check counts as having an unreadable log and is reported with the fetch error of the last attempt (UC-CHECKS-006).

## Alternative and error flows

- **A1, `FACTORY_LOG_PAUSE=60`, default 4 attempts:** the pauses are 60, 120 and 120 seconds (300 in total) and the fourth attempt is made.
- **A2, `FACTORY_LOG_PAUSE=10`, `FACTORY_LOG_ATTEMPTS=50`:** the pauses are 10, 20, 40, 80 and 150 seconds and the sixth attempt is the last.
- **A3, an attempt succeeds before the budget is used up:** the factory stops trying and classifies the check from the log (UC-CHECKS-005).

## Postconditions

- The pauses for one check add up to at most 300 seconds.
- The run's log has one line per failed attempt (FR-CHECKS-021).

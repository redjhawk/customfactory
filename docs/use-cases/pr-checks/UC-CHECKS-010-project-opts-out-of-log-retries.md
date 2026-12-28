# UC-CHECKS-010 A project opts out of log retries on purpose

**Covers:** FR-CHECKS-015, FR-CHECKS-028

## Actor

Owner of a project that sets `FACTORY_LOG_ATTEMPTS` to 1 or 2; factory at the checks gate of the merge stage.

## Preconditions

- `FACTORY_LOG_ATTEMPTS` is `1` or `2`.
- No check of the head commit is still running.
- A failed check has a job link.

## Main flow

1. The factory fetches the log of the failed check.
2. With `FACTORY_LOG_ATTEMPTS=1`, the factory makes this one attempt and no pause or retry follows.
3. With `FACTORY_LOG_ATTEMPTS=2`, a failed first attempt is followed by one pause and a second attempt, and no third.
4. When the log is obtained, the check is classified from it as for any readable check.

## Alternative and error flows

- **A1, the last allowed attempt fails:** the check is reported as unreadable with the fetch error of that last attempt (UC-CHECKS-006).
- **A2, the owner sets 0 or a negative number:** this is not an opt-out; the value is invalid and the default of 4 attempts applies (UC-CHECKS-008).

## Postconditions

- The factory made at most the chosen number of attempts per failed check with a job link, and at least one.
- The three-attempt minimum of FR-CHECKS-015 applies to the default only.

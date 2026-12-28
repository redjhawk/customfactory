# UC-CHECKS-008 An invalid log retry setting falls back to its default

**Covers:** FR-CHECKS-015, FR-CHECKS-023, FR-CHECKS-024

## Actor

Owner of a project that sets `FACTORY_LOG_ATTEMPTS` or `FACTORY_LOG_PAUSE`; factory at the checks gate of the merge stage.

## Preconditions

- `FACTORY_LOG_ATTEMPTS` or `FACTORY_LOG_PAUSE` is set to an invalid value: `FACTORY_LOG_ATTEMPTS` is not a whole number of 1 or more (for example `abc`, `2.5`, empty, `0`, `-2`), or `FACTORY_LOG_PAUSE` is not a whole number of 0 or more (for example `abc`, `1.5`, `-3`, empty).
- No check of the head commit is still running.
- A failed check has a job link, and its log can be fetched.

## Main flow

1. The factory reads the setting and finds it invalid.
2. It uses the default for that setting only: 4 attempts, or a first pause of 10 seconds. A valid setting beside it is used as given.
3. The factory fetches the log of the failed check; when an attempt fails it pauses and tries again as in UC-CHECKS-005.
4. The log is obtained and the check is classified from it as for any readable check (UC-CHECKS-001, UC-CHECKS-003).

## Alternative and error flows

- **A1, every attempt fails:** the check is reported with the fetch error of its last attempt (UC-CHECKS-006), never with "the log was empty" because no attempt was made.
- **A2, `FACTORY_LOG_PAUSE=0`:** a valid value; the attempts follow one another without a pause.

## Postconditions

- A failed check with a job link always gets at least one log fetch attempt, whatever the two settings contain.
- The behaviour is the same as when the invalid setting is unset.

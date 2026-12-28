# UC-CHECKS-007 Learn how to read a log fetch error from the documentation

**Covers:** FR-CHECKS-022, FR-CHECKS-026

## Actor

Owner of a project that uses the factory.

## Preconditions

- A run stopped with `factory:needs-input` and a comment giving the fetch error of a check.

## Main flow

1. The owner opens `docs/OPERATING.md`, section "A check the factory could not read".
2. The section says that the stop comment gives the error of the fetch.
3. It says how to read common errors: a 403 points at the Actions permission of `FACTORY_TOKEN`; a 5xx or an empty log points at GitHub.
4. It tells the owner to re-run the check and comment on the issue.
5. The owner who looks at the merge stage row of `core/docs/WORKFLOW.md` finds that a failed check's log is fetched with retries and an unreadable one is reported with its fetch error.
6. The row, and the upgrade note in `changelog.d/`, say that an invalid `FACTORY_LOG_ATTEMPTS` (including 0 and negative numbers) or `FACTORY_LOG_PAUSE` falls back to its default, that 1 or 2 attempts are allowed, and that the pauses for one check never pass five minutes (the last pause is shortened to what is left and no attempt follows it).

## Alternative and error flows

- **A1, the error is not one of the listed ones:** the owner still reads the error in the comment and takes the same step: re-run the check and comment.

## Postconditions

- The owner knows what to check next without reading the factory's code.

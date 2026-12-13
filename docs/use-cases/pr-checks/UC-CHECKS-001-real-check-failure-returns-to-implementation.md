# UC-CHECKS-001 A real check failure returns the change to implementation

**Covers:** FR-CHECKS-010, FR-CHECKS-011, FR-CHECKS-012, FR-CHECKS-014

## Actor

Factory, at the checks gate of the merge stage.

## Preconditions

- The change has a pull request and no check of its head commit is still running.

## Main flow

1. The factory reads the checks of the head commit.
2. At least one check failed, its log is readable and matches no account-limit pattern: a real check failure.
3. The factory returns the change to implementation and counts the return for failed checks.
4. The factory writes the blocking findings: for each real check failure, its name, its link and the end of its log.

## Alternative and error flows

- **A1, other unsuccessful checks coexist** (cancelled, usage-limited, unreadable log): the change still returns to implementation; the blocking findings contain only the real check failures, and the other checks add nothing to the count.
- **A2, every check passes or no check exists:** the merge stage continues as before (FR-CHECKS-014).

## Postconditions

- The change is back at implementation with findings naming each real check failure, its link and its log end.
- The count of returns for failed checks rose by one, whatever other unsuccessful checks existed.

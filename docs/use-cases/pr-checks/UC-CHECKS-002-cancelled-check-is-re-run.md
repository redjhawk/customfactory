# UC-CHECKS-002 A cancelled check is re-run

**Covers:** FR-CHECKS-001, FR-CHECKS-002, FR-CHECKS-003, FR-CHECKS-012, FR-CHECKS-013

## Actor

Factory, at the checks gate of the merge stage. The owner answers a stop.

## Preconditions

- No check of the head commit is still running.
- No real check failure, no usage-limited check and no failed check with an unreadable log exists.
- At least one check is cancelled (by a newer push, the owner or GitHub).

## Main flow

1. The factory re-runs the cancelled checks.
2. The factory waits for their new result.
3. The factory decides again with the usual rules (for example the checks pass and the merge stage continues).

## Alternative and error flows

- **A1, a re-run check is cancelled again:** the run stops with `factory:needs-input`; the comment names the cancelled checks with their links. The owner answers and a new run reads the checks again.
- **A2, the re-run cannot be started** (permission refused, run no longer available): the run stops with `factory:needs-input`; the comment names the check, its link and the reason.
- **A3, the re-run check fails for real:** see UC-CHECKS-001.

## Postconditions

- The change never went back to implementation because of a cancelled check, and the count of returns for failed checks is unchanged.

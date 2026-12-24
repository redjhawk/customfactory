# UC-REPAIRCOMP-006 The owner closes a one-way repair without merging

**Covers:** FR-REPAIRCOMP-015

## Actor

Owner; supervisor.

## Preconditions

- A one-way repair's pull request is open and the issue is `factory:needs-human` (UC-REPAIRCOMP-003).

## Main flow

1. The owner closes the pull request without merging it.
2. At its next passes, the supervisor does not relaunch the issue and starts no new repair for it; it keeps waiting for the owner.
3. The owner later comments on the issue; the issue resumes as for any stop.

## Alternative and error flows

- **A1, the owner never answers:** the issue stays `factory:needs-human`.

## Postconditions

- The issue stays `factory:needs-human` until the owner comments.

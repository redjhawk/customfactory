# UC-REQCLOSE-003 A finished request closes in a repository with no release

**Covers:** FR-REQCLOSE-007, FR-REQCLOSE-011

## Actor

Supervisor; owner (reads the request and the summary).

## Preconditions

- An open request has at least one sub-issue, and every descendant is closed.
- The repository has no published release, or none of the descendants has a merged pull request (all were closed without one).

## Main flow

1. On a pass, the supervisor finds the request finished and no release to name.
2. It posts a comment that lists every descendant as in UC-REQCLOSE-001 and says that no release names the request.
3. It sets no milestone.
4. It closes the request.
5. The summary has the line `#<n> closed, no release`.

## Alternative and error flows

- **A1, the repository has releases but one pull request is in none of them:** this is not this case; the request waits (UC-REQCLOSE-002).

## Postconditions

- The request is closed with one comment naming no release and has no milestone.

# UC-REQCLOSE-001 A finished request closes in the release that contains its work

**Covers:** FR-REQCLOSE-001, FR-REQCLOSE-004, FR-REQCLOSE-005, FR-REQCLOSE-006, FR-REQCLOSE-009, FR-REQCLOSE-011

## Actor

Supervisor; owner (reads the request, its milestone and the summary).

## Preconditions

- An open request has use cases A and B, and possibly technical tasks below them.
- Every descendant is closed (completed or not planned).
- The merged pull requests of the descendants are all contained in published release tags; v1.3.0 is the earliest one containing them all.

## Main flow

1. On a pass, the supervisor checks the open request and finds it finished.
2. It takes the earliest published release whose tag contains the merge commit of every pull request of every descendant: v1.3.0.
3. It posts the comment: first line `Released in v1.3.0`, then one line per descendant with number, title and pull requests.
4. It sets the milestone `v1.3.0` on the request, creating it when missing.
5. It closes the request.
6. Its summary has the line `#<n> closed, released in v1.3.0`.
7. The owner opens Issues → Milestones → `v1.3.0` and finds the request listed.

## Alternative and error flows

- **A1, the milestone exists already:** it is reused; no second milestone is created.
- **A2, a descendant was closed as not planned or without a merged pull request:** it counts as closed, adds no release constraint, and is listed as `closed without a pull request`.
- **A3, v1.3.0 is a draft release:** it is ignored; the earliest published release containing the work (for example v1.3.1) is used.
- **A4, the request has `factory-hold`:** it is closed by the same rules.
- **A5, the request was already finished before this change shipped:** the first pass after the update closes it by the same rules.
- **A6, the request is already closed:** the supervisor does not touch it.

## Postconditions

- The request is closed, with one comment and the milestone naming the same version.
- The request is listed in the milestone of its release.

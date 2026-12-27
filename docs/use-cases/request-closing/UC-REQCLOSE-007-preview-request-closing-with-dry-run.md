# UC-REQCLOSE-007 Preview the closing of requests with `--dry-run`

**Covers:** FR-REQCLOSE-011, FR-REQCLOSE-013

## Actor

Owner.

## Preconditions

- A finished request whose work is in the published release v1.3.0, and a finished request waiting for a release.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The output has the same summary lines as a real pass: `#<n> closed, released in v1.3.0` and `#<m> finished, waiting for a release`.
3. No comment is posted, no milestone is created or set, and no request is closed.

## Alternative and error flows

- **A1, a request would close with no release:** the line `#<n> closed, no release` is printed, and nothing changes.

## Postconditions

- Every request is unchanged on GitHub.

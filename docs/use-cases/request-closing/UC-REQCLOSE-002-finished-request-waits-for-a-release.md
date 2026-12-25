# UC-REQCLOSE-002 A finished request waits for a release

**Covers:** FR-REQCLOSE-005, FR-REQCLOSE-008, FR-REQCLOSE-011

## Actor

Supervisor; owner (reads the summary).

## Preconditions

- An open request has use cases A and B, both closed.
- The repository has published releases, the latest being v1.3.0.
- A's pull request is in v1.3.0; B's pull request was merged after it and is in no published release.

## Main flow

1. On a pass, the supervisor finds the request finished but one pull request in no published release.
2. The request stays open; no comment, milestone or closing is made.
3. The summary has the line `#<n> finished, waiting for a release`.
4. The same happens on each following pass until a release is published.
5. Once v1.3.1 is published and contains B's pull request, a pass closes the request as in UC-REQCLOSE-001, with the comment `Released in v1.3.1` and the milestone `v1.3.1`.

## Alternative and error flows

- **A1, a release is published that does not contain B's pull request:** the request keeps waiting.
- **A2, the only release containing the work is a draft:** the request keeps waiting until it is published.

## Postconditions

- Nothing is posted on the request while it waits.
- The owner sees the waiting request in the supervisor's summary.

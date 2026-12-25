# UC-REQCLOSE-005 A reopened request closes again only for new work

**Covers:** FR-REQCLOSE-010, FR-REQCLOSE-011

## Actor

Owner (reopens the request); supervisor.

## Preconditions

- The supervisor closed a request in v1.3.0 with a closing comment listing its descendants.
- The owner reopened the request.

## Main flow

1. On each pass, the supervisor finds every descendant listed in the latest closing comment. The request stays open and nothing is posted.
2. The owner adds use case C, which is merged and released in v1.4.0.
3. A pass finds a descendant not listed in the latest closing comment and the rules of UC-REQCLOSE-001 hold.
4. The supervisor posts `Released in v1.4.0` with all descendants, sets the milestone `v1.4.0` and closes the request.

## Alternative and error flows

- **A1, the new descendant is released in the same version as an earlier closing comment names:** the supervisor closes the request without posting a second comment for that version (the same for a second "no release" comment).
- **A2, the new descendant is not finished or not released yet:** the request stays open as in UC-REQCLOSE-004 or UC-REQCLOSE-002.

## Postconditions

- The request never has two closing comments naming the same version.

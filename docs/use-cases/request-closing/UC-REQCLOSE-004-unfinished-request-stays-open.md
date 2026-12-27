# UC-REQCLOSE-004 A request with open work or no sub-issue stays open

**Covers:** FR-REQCLOSE-001, FR-REQCLOSE-002, FR-REQCLOSE-003, FR-REQCLOSE-004

## Actor

Supervisor; owner.

## Preconditions

- An open request, in one of these states:
  - use case A is merged and released, and the technical task T below A is still open;
  - use case B is still open;
  - the request has no sub-issue.

## Main flow

1. On a pass, the supervisor checks the request, descendants at any depth included.
2. It finds an open descendant, or no sub-issue.
3. The request stays open; no comment, milestone or summary line about closing is made.
4. When the open descendant is later closed (completed or not planned) and the rules of UC-REQCLOSE-001 to 003 hold, a later pass closes the request.

## Alternative and error flows

- **A1, the request has `factory-hold`:** it is checked like any other; the hold does not change this outcome.
- **A2, a request with no sub-issue:** the factory never closes it, however many passes run.

## Postconditions

- The request is unchanged.

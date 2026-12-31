# UC-SPLITCLOSE-004 No component merged: the split issue waits for the owner

**Covers:** FR-SPLITCLOSE-008

## Actor

Supervisor; owner.

## Preconditions

- An open split issue has two component sub-issues, both closed as not planned.

## Main flow

1. On a pass, the supervisor finds every component finished and none merged.
2. The split issue stays open and gets no comment.
3. The summary has `#<n> split issue kept open, no component merged, waiting for the owner`.
4. On the next pass, the same happens: the line appears again, and still no comment.
5. The owner reads the line and decides: closes the split issue by hand when the change is abandoned, or reopens or adds a component sub-issue to build it.

## Alternative and error flows

- **A1, the owner adds a component sub-issue and it is merged:** the split issue then closes by the usual rules (UC-SPLITCLOSE-001).

## Postconditions

- The split issue is never closed on its own while no component is merged.

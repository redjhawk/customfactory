# UC-OWNERWAIT-002: The focus passes on when issues wait for each other

**Covers:** FR-OWNERWAIT-002, FR-OWNERWAIT-005, FR-OWNERWAIT-007

## Actor

Supervisor (the owner reads its summary).

## Preconditions

- Request #140 is in focus. Its only issues in the factory are #12 and #15, both stopped and each waiting for the other.
- Request #150 has a ready use case #155. A place is free.

## Main flow

1. The supervisor follows the wait of #12 to #15 and back to #12, an issue already on its path.
2. The wait cannot end without the owner; the same holds for #15. Both count as issues that wait for a person.
3. #140 has no candidate, so the focus passes to #150 and #155 is launched.
4. The summary has `#12, #15 wait for each other` and `request #140 waits for the owner (#15, #12); next: request #150`.

## Alternative and error flows

- **1a. An issue waits for itself:** the line is `#12 waits for itself`.
- **1b. The cycle is longer (through a chain or sub-issues):** one line lists the issues of the cycle once, lowest first.
- **1c. Another stopped issue #W waits for an issue of the cycle:** its line is `#W waits for #12, #15, which wait for each other`.
- **2a. An issue of the cycle also waits for an issue that goes on:** see UC-OWNERWAIT-003.

## Postconditions

- Nothing is commented, labelled or stopped; the cycle is not broken.

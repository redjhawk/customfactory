# UC-SPLITCLOSE-008 Unreadable information or an interrupted closing

**Covers:** FR-SPLITCLOSE-004, FR-SPLITCLOSE-010, FR-SPLITCLOSE-011

## Actor

Supervisor; owner.

## Preconditions

- Several open split issues are finished.
- For one of them (X), GitHub cannot be read for its sub-issues, their state, their pull requests or its comments; or for another (Y), posting the comment or closing fails.

## Main flow

1. The supervisor cannot read what it needs for X.
2. X stays open and nothing is posted on it. The summary has `#<X> split issue not checked, <reason>`.
3. The supervisor still checks and closes the other split issues in the same pass.
4. A later pass checks X again and closes it by the usual rules.

## Alternative and error flows

- **A1, the comment was posted but the closing failed (Y):** Y stays open. The summary has `#<Y> split issue not closed, <reason>`. A later pass closes it without a second comment, because the latest split closing comment already lists all its components.
- **A2, the comment itself failed:** Y stays open with no comment; a later pass tries again.
- **A3, a run's comment was posted and its closing failed:** the supervisor's next pass closes the split issue without a second comment.

## Postconditions

- No split issue is closed on partial information, and no second split closing comment lists the same components.

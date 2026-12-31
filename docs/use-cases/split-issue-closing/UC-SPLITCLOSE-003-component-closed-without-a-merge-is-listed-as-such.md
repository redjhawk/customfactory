# UC-SPLITCLOSE-003 A component closed without a merge is listed as such

**Covers:** FR-SPLITCLOSE-002, FR-SPLITCLOSE-003, FR-SPLITCLOSE-005, FR-SPLITCLOSE-009

## Actor

Owner; supervisor.

## Preconditions

- An open split issue has three component sub-issues: two merged, one closed as not planned.

## Main flow

1. On its pass, the supervisor finds every component finished and two of them merged.
2. The supervisor posts the split closing comment. Its first line is `Every component of this change is finished; 2 of 3 merged.`; the list shows two components with `merged in #<pr>` and one with `closed without a merge`.
3. The supervisor closes the split issue.
4. The summary has `#<n> split issue closed, 2 of 3 components merged`.

## Alternative and error flows

- **A1, a component has several merged pull requests linked as closing it:** its line lists them all, separated by commas.

## Postconditions

- The split issue is closed. Its comment never says that every component is merged.

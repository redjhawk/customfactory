# UC-ISSUEID-273-02: A changed requirement keeps its identifier

**Covers:** FR-ISSUEID-003

## Actor

Specification agent (functional specifier, use-case writer or technical specifier) of a change.

## Preconditions

- Issue 300 changes what the existing `FR-CLCHECK-008` says.

## Main flow

1. The agent reads in its prompt that existing identifiers, in either form, keep their form and number.
2. It edits the text of `FR-CLCHECK-008` in place.
3. It writes any requirement that is new in this change as `FR-CLCHECK-300-01`.
4. The requirement is still `FR-CLCHECK-008` after the change.

## Alternative and error flows

- **2a. The modified identifier is issue-numbered** (for example `FR-CLCHECK-235-01`): it keeps that form and number, not issue 300's.
- **2b. The same rule for use cases and technical identifiers:** a modified `UC-` or `TS-` identifier is kept as it is.

## Postconditions

- No existing identifier is renumbered or renamed.

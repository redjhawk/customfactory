# UC-ISSUEID-273-05: A deleted issue-numbered requirement fails the implement gate

**Covers:** FR-ISSUEID-008

## Actor

Factory, running the implement gate; the developer.

## Preconditions

- A specification defines `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02`.

## Main flow

1. The developer deletes the line of `FR-CLCHECK-235-02` from the specification.
2. The gate treats each issue-numbered requirement line as its own requirement, as it does sequential ones.
3. The gate fails with `requirement FR-CLCHECK-235-02 was deleted from <file>`, although `FR-CLCHECK-235-01` remains.
4. The developer restores the line and builds the requirement; the gate passes.

## Alternative and error flows

- **1a. The developer empties the line instead:** the gate fails with `requirement FR-CLCHECK-235-02 was emptied in <file>`.
- **1b. A `TS-` requirement of issue-numbered form:** the gate handles it the same way.

## Postconditions

- No issue-numbered requirement disappears unnoticed.

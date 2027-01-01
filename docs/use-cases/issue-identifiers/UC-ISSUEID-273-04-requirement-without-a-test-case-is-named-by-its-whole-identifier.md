# UC-ISSUEID-273-04: A requirement without a test case is named by its whole identifier

**Covers:** FR-ISSUEID-007

## Actor

Factory, running the test case gate; the test designer fixes the result.

## Preconditions

- The change defines `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02`.

## Main flow

1. The test designer writes test cases that cite `FR-CLCHECK-235-01` only.
2. The gate checks each requirement the change defines or modifies by its whole identifier.
3. The gate fails with `requirement FR-CLCHECK-235-02 has no test case`.
4. The test designer adds a test case citing `FR-CLCHECK-235-02`; the gate passes.

## Alternative and error flows

- **2a. A test case cites only `FR-CLCHECK-235-010`:** it does not count for `FR-CLCHECK-235-01`.
- **2b. The change modifies a sequential requirement (`FR-CLCHECK-008`):** the gate checks it the same way.

## Postconditions

- Every requirement of the change, in either form, has a test case.

# UC-ISSUEID-273-03: Gates pass on a specification with both forms

**Covers:** FR-ISSUEID-005, FR-ISSUEID-006, FR-ISSUEID-009, FR-ISSUEID-010

## Actor

Factory, running the gates of a change.

## Preconditions

- A subject holds `FR-CLCHECK-001` to `FR-CLCHECK-012`, and the change adds `FR-CLCHECK-235-01`.

## Main flow

1. The spec gate reads the changed functional specification and finds both forms of requirement; it passes.
2. The use case gate reads a use case that cites `FR-CLCHECK-235-01` and `FR-CLCHECK-008`; it passes.
3. The later gates and scripts that read `FR-`, `UC-` or `TS-` identifiers read each identifier whole and pass as they would on sequential identifiers.

## Alternative and error flows

- **1a. The changed specifications define no requirement in either form:** the spec gate fails, as today.
- **2a. A use case cites only issue-numbered identifiers, or only sequential ones:** the use case gate passes.
- **3a. `FR-CLCHECK-235-01` next to `FR-CLCHECK-235-010`:** no script truncates or merges them.

## Postconditions

- Mixing the two forms changes no gate outcome.

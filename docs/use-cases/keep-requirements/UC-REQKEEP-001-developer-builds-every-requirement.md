# UC-REQKEEP-001 The developer builds every requirement and updates the technical specification only for how it is built

**Covers:** FR-REQKEEP-001, FR-REQKEEP-002, FR-REQKEEP-003, FR-REQKEEP-016

## Actor

Developer (the agent of the `implement` stage); factory.

## Preconditions

- A change is at the `implement` stage with its functional and technical specifications and its tests.
- The project allows what the requirements need.

## Main flow

1. The developer reads the specifications and finds every `FR-` and `TS-` requirement of the change.
2. The developer builds each of them.
3. Where the code ends up with other file names or another structure than the technical specification says, the developer updates the technical specification to say how it was built.
4. Every requirement line keeps its ID and its text (or an extended text); none is removed or weakened.
5. The implement gate runs; its requirement check passes.
6. The change advances to the next stage.

## Alternative and error flows

- **A1, a requirement cannot be built:** the developer does not leave it unbuilt and does not edit the specification to drop it; the stop of UC-REQKEEP-002 or UC-REQKEEP-003 applies.
- **A2, a requirement line moves, is reworded or a new one is added while building:** the gate does not object (see UC-REQKEEP-005).

## Postconditions

- Every requirement of the change is built.
- Only the owner removes or changes a requirement.

# UC-ISSUEID-273-01: Parallel changes to one subject define no identifier twice

**Covers:** FR-ISSUEID-001, FR-ISSUEID-002, FR-ISSUEID-004

## Actor

Owner, with stage agents writing the specifications of two changes.

## Preconditions

- Issues 216 and 235 both add a requirement and a use case to the subject CLCHECK, on parallel branches.
- The subject already holds sequential identifiers such as `FR-CLCHECK-012`.

## Main flow

1. The spec, use case and technical specification agents of issue 235 read the common rules and their stage prompt: new identifiers carry the number of the change's issue.
2. They write `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02`, the file `UC-CLCHECK-235-01-<slug>.md`, and `TS-CLCHECK-235-01` when a technical identifier is needed.
3. The agents of issue 216 do the same on their branch and write `FR-CLCHECK-216-01`, `UC-CLCHECK-216-01`.
4. The owner merges both changes with their identifiers as written.
5. No identifier is defined twice, and each names one thing.

## Alternative and error flows

- **2a. A later run of the same change:** the agent continues after the highest `NN` the change already used in that subject (`FR-CLCHECK-235-03`), never restarting at `01`.
- **2b. A second subject in the same change:** `NN` starts at `01` again for that subject.
- **2c. Test cases:** they stay `TC-NNN`, numbered within the change.

## Postconditions

- Every new identifier carries its issue number; existing sequential identifiers are untouched.

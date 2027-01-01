# Identifiers numbered by their issue

## Purpose

Several changes to the same subject can be in progress at once without two of them giving one identifier to different requirements. A new requirement, use case or technical identifier carries the number of the change's issue, so no other change can choose it. Existing identifiers keep their form and number.

## Actors

- **Owner**: keeps several changes to one subject in progress and merges them.
- **Stage agents**: the functional specifier, the use-case writer, the test designer and the technical specifier, who write identifiers; the developer and the reviewers, who read them.
- **Factory**: the gates that read identifiers.

## Scope

- The form of new `FR-`, `UC-` and `TS-` identifiers, in the stage prompts.
- Every gate and script of the factory that reads `FR-`, `UC-` or `TS-` identifiers: it accepts both forms.
- The evaluations of the specification, use case and technical specification stages.
- The documentation (`core/docs/WORKFLOW.md`, `docs/FUNCTIONAL_SPECIFICATIONS.md`, `core/docs/UPDATING.md`, any other guide that shows the form of an identifier) and a changelog fragment.

## Exclusions

- Renumbering existing identifiers, in this repository or in a project that updates.
- Holding back a change while another one edits the same specification.
- Test case numbers `TC-NNN`: they stay numbered within their change.
- Decision record numbers.
- A check that finds an identifier defined twice.

## Definitions

- **Issue-numbered identifier**: `FR-<SUBJECT>-<issue>-NN`, `UC-<SUBJECT>-<issue>-NN` or `TS-<SUBJECT>-<issue>-NN`, where `<issue>` is the number of the change's issue (digits, no leading zero, no `#`) and `NN` is a sequence of at least two digits.
- **Sequential identifier**: the earlier form `FR-<SUBJECT>-NNN`, `UC-<SUBJECT>-NNN` or `TS-<SUBJECT>-NNN`, `NNN` three digits.
- **Subject**: capitals, digits and hyphens, starting with a capital or a digit and not ending in a hyphen (`CLCHECK`, `AB-2`, `2FA`).
- An identifier is always read whole: `FR-CLCHECK-235-01` is one identifier, never `FR-CLCHECK-235` followed by text, and `FR-CLCHECK-235-01` is not part of `FR-CLCHECK-235-010`.

## Behaviour

### New identifiers

- **FR-ISSUEID-001**: The spec, use case and technical specification prompts tell the agent to give every identifier it creates the issue-numbered form, with the number of the change's issue: `FR-<SUBJECT>-<issue>-NN` for a requirement, `UC-<SUBJECT>-<issue>-NN` for a use case (its file `UC-<SUBJECT>-<issue>-NN-<slug>.md`), `TS-<SUBJECT>-<issue>-NN` for a technical identifier.
- **FR-ISSUEID-002**: `NN` starts at `01` for each change and subject, and each new identifier of that change and subject takes the next one (`01`, `02`, …). A later run of the same change continues after the highest `NN` the change already used in that subject.
- **FR-ISSUEID-003**: The prompts say that existing identifiers, in either form, keep their form and number; a change that modifies an existing requirement, use case or technical identifier keeps its identifier.
- **FR-ISSUEID-004**: The common rules of the stage prompts state both forms: new identifiers are issue-numbered, existing sequential ones stay valid and are never renumbered, and test cases stay `TC-NNN` within their change.

### Gates accept both forms

- **FR-ISSUEID-005**: The spec gate passes when the changed functional specifications define only issue-numbered requirements, only sequential ones, or both; it fails, as today, when they define none.
- **FR-ISSUEID-006**: The use case gate accepts a use case that cites only issue-numbered `FR-` identifiers, only sequential ones, or both.
- **FR-ISSUEID-007**: The test case gate checks each requirement the change defines or modifies, in either form, by its whole identifier: it names each one with no test case (`requirement FR-CLCHECK-235-02 has no test case`), a test case citing `FR-CLCHECK-235-01` does not count for `FR-CLCHECK-235-02`, and one citing only `FR-CLCHECK-235-010` does not count for `FR-CLCHECK-235-01`.
- **FR-ISSUEID-008**: The implement gate's requirement check treats each issue-numbered `FR-` and `TS-` requirement line as its own requirement, as it does for sequential ones: deleting or emptying `FR-CLCHECK-235-02` fails the gate with `requirement FR-CLCHECK-235-02 was deleted from <file>` (or `was emptied in <file>`), even while `FR-CLCHECK-235-01` remains.
- **FR-ISSUEID-009**: A specification that mixes both forms passes every gate exactly as it would if all its identifiers were sequential.
- **FR-ISSUEID-298-01**: A subject that starts with a digit is read like any other, in both forms: the spec gate counts `FR-2FA-001` and `FR-2FA-273-01` as requirements, the use case gate accepts a use case citing only one of them, the test case gate names each one that has no test case (`requirement FR-2FA-273-01 has no test case`), and the implement gate fails when the line of either is deleted or emptied (`requirement FR-2FA-001 was deleted from <file>`).
- **FR-ISSUEID-010**: No other script, prompt or check of the factory that reads `FR-`, `UC-` or `TS-` identifiers rejects, truncates or merges issue-numbered identifiers.

### Evaluations

- **FR-ISSUEID-011**: The evaluations of the spec, use case and technical specification stages pass only when the identifiers the agent creates carry the issue number of the evaluated issue in the issue-numbered form, and every identifier that existed in the fixture is still there with its number and meaning.

### Documentation

- **FR-ISSUEID-012**: `core/docs/WORKFLOW.md`, `docs/FUNCTIONAL_SPECIFICATIONS.md` and every other guide that shows the form of an identifier show the issue-numbered form for new identifiers and say that the sequential form stays valid.
- **FR-ISSUEID-013**: `core/docs/UPDATING.md` says that a project updating to this release has nothing to renumber: its existing identifiers stay valid and only new ones take the issue-numbered form.
- **FR-ISSUEID-014**: The change has a changelog fragment in `changelog.d/` saying that new identifiers carry their issue number, that existing identifiers keep theirs, and that the gates accept both forms.

## Success flows

1. Issue 235 adds two requirements to the subject CLCHECK → they are `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02`; the spec gate passes.
2. Issues 216 and 235 each add a requirement and a use case to CLCHECK on parallel branches → one writes `FR-CLCHECK-216-01` and `UC-CLCHECK-216-01`, the other `FR-CLCHECK-235-01` and `UC-CLCHECK-235-01`; after both merge with their identifiers as written, no identifier is defined twice.
3. Issue 300 changes what `FR-CLCHECK-008` says → it is still `FR-CLCHECK-008`.
4. A subject holds `FR-CLCHECK-001` … `FR-CLCHECK-012` and the change adds `FR-CLCHECK-235-01` → every gate passes as it does today.

## Failure flows

1. The test cases of issue 235 cite `FR-CLCHECK-235-01` only → the test case gate fails with `requirement FR-CLCHECK-235-02 has no test case`.
2. The developer deletes the line of `FR-CLCHECK-235-02` → the implement gate fails with `requirement FR-CLCHECK-235-02 was deleted from <file>`.

## Acceptance criteria

- The four acceptance examples of the issue hold: issue 235's two requirements are `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02`; parallel changes 216 and 235 define no identifier twice after both merge; `FR-CLCHECK-008` keeps its number when changed; a specification with both forms passes every gate as today.
- The offline tests include a subject that mixes both forms, and the gates pass on it.
- The offline tests include a subject that starts with a digit (`2FA`), in both forms, read by the spec, use case, test case and implement gates.
- The technical specification of this subject documents the same subject grammar the gates use: a subject may start with a digit.
- Every `FR-ISSUEID-` requirement above is checked by an offline test, an evaluation or the review.

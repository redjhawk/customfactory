# Issue #273 [#127] Give new identifiers the number of their issue

Part of #127

**Outcome**
The owner can have several changes to the same subject in progress without two of them using one identifier for different requirements.

**Situation**
Each change takes the next free number of its subject on its own branch. #235 and #216 both created `FR-CLCHECK-013` and `UC-CLCHECK-005`, with different meanings, and `main` got the one that merged first. The merge agent must keep identifiers unchanged, so merging the other would leave duplicates. Renumbering at the merge would also touch locked tests and the change's records.

**Visible behavior**
- A change creates a requirement, use case or technical identifier → it carries the number of the change's issue, so another change cannot choose it.
- Two changes add requirements to the same subject in parallel → both merge with their identifiers as written, and each identifier names one thing.

**Decision rules**
1. New identifiers are `FR-<SUBJECT>-<issue>-NN`, `UC-<SUBJECT>-<issue>-NN` and `TS-<SUBJECT>-<issue>-NN`; `NN` starts at 01 in each change and subject.
2. Existing identifiers (`FR-<SUBJECT>-NNN` and the like) keep their form and number and stay valid everywhere. Nothing is renumbered.
3. A change that modifies an existing requirement keeps its identifier.
4. `TC-NNN` stays as it is: test cases are numbered within their change.
5. Every gate, script, prompt and check that reads identifiers accepts both forms.

**Acceptance examples**
- Issue 235 adds two requirements to the subject CLCHECK → `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02`.
- Issues 216 and 235 each add a requirement and a use case to CLCHECK on parallel branches → after both merge, no identifier is defined twice.
- Issue 300 changes what `FR-CLCHECK-008` says → it is still `FR-CLCHECK-008`.
- A specification with both forms → every gate passes as it does today.

**Feature path**
1. Run the evaluations of the specification, use case and technical specification stages → new identifiers carry the issue number and existing ones are unchanged.
2. Run the offline tests with a subject that mixes both forms → the gates pass.

**Out of scope**
- Renumbering existing identifiers.
- Holding back a change while another one edits the same specification.
- Numbers of decision records (ADR).

**Documentation**
- `core/docs/WORKFLOW.md`, `docs/FUNCTIONAL_SPECIFICATIONS.md` and any other guide that shows the form of an identifier: the new form, and that the old one stays valid.
- `core/docs/UPDATING.md`: a project that updates has nothing to renumber.
- The changelog fragment of the change in `changelog.d/`.

**Depends on**
- nothing.


## Comments by trusted authors


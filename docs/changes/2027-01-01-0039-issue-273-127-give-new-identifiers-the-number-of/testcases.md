# Test cases: identifiers numbered by their issue (#273)

Automated cases go in `tests/gates.test.sh` (real git repository, real gate functions, as the existing gate tests do). Instruction wording in prompts and guides is never pinned by a test: those cases are checked by review, and the evaluations prove what the agent does.

Fixture `mixed`: a subject CLCHECK whose `functional.md` holds `FR-CLCHECK-001` … `FR-CLCHECK-012` (sequential) on the base branch. The change adds `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02` (list items `- **FR-…**: text`), with `docs/use-cases/x/UC-CLCHECK-235-01-….md`, a `technical.md` and a `testcases.md`.

## Gates

### TC-001 Spec gate passes with issue-numbered requirements only
Covers: FR-ISSUEID-005, UC-ISSUEID-273-03. Level: integration.
- Given a change whose only added requirements are `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02`
- When the spec gate runs
- Then it passes (exit 0, no output).
- Corner: a table row `| FR-CLCHECK-235-01 |` and a heading `### FR-CLCHECK-235-01` count as definitions too.

### TC-002 Spec gate passes with both forms and fails with none
Covers: FR-ISSUEID-005, FR-ISSUEID-009, UC-ISSUEID-273-03. Level: integration.
- Given fixture `mixed` with one added sequential requirement `FR-CLCHECK-013` and one added `FR-CLCHECK-235-01`
- When the spec gate runs, then it passes.
- Given instead a change whose added lines only cite `FR-CLCHECK-235-01` in prose (`see FR-CLCHECK-235-01`), or add no requirement
- When the spec gate runs, then it fails with a message saying the functional specs define no requirement.

### TC-003 Only the added definition counts as modified
Covers: FR-ISSUEID-005, FR-ISSUEID-007, UC-ISSUEID-273-02. Level: integration.
- Given fixture `mixed` where the change edits the text of the line `FR-CLCHECK-008` and adds nothing else
- When the spec gate and the test case gate run on a `testcases.md` citing `FR-CLCHECK-008`
- Then both pass; with a `testcases.md` that does not cite it, the test case gate prints `requirement FR-CLCHECK-008 has no test case`.

### TC-004 Use case gate accepts issue-numbered, sequential and mixed citations
Covers: FR-ISSUEID-006, FR-ISSUEID-009, UC-ISSUEID-273-03. Level: integration.
- Given three use case files citing respectively only `FR-CLCHECK-235-01`, only `FR-CLCHECK-008`, and both
- When the use case gate runs on each
- Then all three pass.
- Corner: a file citing no FR identifier (`FR-CLCHECK-` without number, or only `UC-CLCHECK-235-01`) fails with `<file> does not reference any FR ID`.

### TC-005 Test case gate names a requirement by its whole identifier
Covers: FR-ISSUEID-007, UC-ISSUEID-273-04. Level: integration.
- Given the change defines `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02` and `testcases.md` cites `FR-CLCHECK-235-01` only (with a `TC-001` case)
- When the test case gate runs
- Then it fails and prints exactly `requirement FR-CLCHECK-235-02 has no test case`, and not a line for `FR-CLCHECK-235-01`.
- When `testcases.md` cites both, it passes.

### TC-006 A longer identifier does not satisfy a shorter one
Covers: FR-ISSUEID-007, UC-ISSUEID-273-04. Level: integration.
- Given the change defines `FR-CLCHECK-235-01` and `testcases.md` cites `FR-CLCHECK-235-010` only
- When the test case gate runs
- Then it fails with `requirement FR-CLCHECK-235-01 has no test case`.
- Corner: the same with the sequential `FR-CLCHECK-013` defined and only `FR-CLCHECK-0130` or `FR-CLCHECK-013-01` cited (fails); a case citing `FR-CLCHECK-235-01,` or `(FR-CLCHECK-235-01)` with punctuation counts.

### TC-007 A requirement of another change's number does not count
Covers: FR-ISSUEID-007. Level: integration.
- Given the change defines `FR-CLCHECK-235-01` and `testcases.md` cites only `FR-CLCHECK-216-01` and `FR-CLCHECK-235`
- When the test case gate runs
- Then it fails with `requirement FR-CLCHECK-235-01 has no test case`.

### TC-008 Implement gate fails when an issue-numbered requirement is deleted
Covers: FR-ISSUEID-008, UC-ISSUEID-273-05. Level: integration.
- Given a change at the implement start with `FR-CLCHECK-235-01` and `FR-CLCHECK-235-02` filled in `functional.md`, and the implementation removes the `FR-CLCHECK-235-02` line while `FR-CLCHECK-235-01` stays
- When the implement (green) requirement check runs
- Then it fails and prints `requirement FR-CLCHECK-235-02 was deleted from docs/specifications/clcheck/functional.md`, and no line for `FR-CLCHECK-235-01`.

### TC-009 Implement gate fails when an issue-numbered requirement is emptied
Covers: FR-ISSUEID-008, UC-ISSUEID-273-05. Level: integration.
- Given the same start, and the implementation leaves `- **FR-CLCHECK-235-02**:` with no text
- When the requirement check runs
- Then it prints `requirement FR-CLCHECK-235-02 was emptied in docs/specifications/clcheck/functional.md`.
- Corner: the same for a `TS-CLCHECK-235-01` line in `technical.md`, in a table row and in a heading form.

### TC-010 Implement gate accepts a moved or reworded issue-numbered requirement
Covers: FR-ISSUEID-008, FR-ISSUEID-009. Level: integration.
- Given the start of TC-008, and the implementation moves `FR-CLCHECK-235-02` to `technical.md`-side file or rewords it with text kept
- When the requirement check runs
- Then it passes.
- Corner: `FR-CLCHECK-235-01` remaining does not hide the deletion of `FR-CLCHECK-235-02` (TC-008), and `FR-CLCHECK-235-01` is not matched as a prefix of `FR-CLCHECK-235-010` when only the latter remains (the check prints `was deleted` for `-01`).

### TC-011 A subject mixing both forms passes every gate as an all-sequential one
Covers: FR-ISSUEID-009, FR-ISSUEID-005, FR-ISSUEID-006, FR-ISSUEID-007, FR-ISSUEID-008, UC-ISSUEID-273-03. Level: integration (end of the gate chain).
- Given fixture `mixed` with a complete change: the spec, use case, test case and technical gates and the implement requirement check (nothing deleted)
- When each gate runs in order
- Then every one passes, exactly as it does on the same change with all identifiers sequential (`FR-CLCHECK-013`, `FR-CLCHECK-014`).

### TC-012 Parallel changes define no identifier twice
Covers: FR-ISSUEID-001, FR-ISSUEID-002, FR-ISSUEID-009, UC-ISSUEID-273-01. Level: integration.
- Given two branches from the same base, issue 216 adding `FR-CLCHECK-216-01` and `UC-CLCHECK-216-01` and issue 235 adding `FR-CLCHECK-235-01` and `UC-CLCHECK-235-01` to CLCHECK, each passing its gates
- When the branches are merged with git (no conflict resolution renumbering anything)
- Then `functional.md` holds each of the two requirement identifiers exactly once, and the spec gate and test case gate of each change still pass on the merged tree.
- Corner: both branches append at the end of the file, so the merge needs a trivial conflict resolution keeping both sides; no identifier changes.

### TC-013 Other readers of identifiers keep issue-numbered identifiers whole
Covers: FR-ISSUEID-010. Level: integration.
- Given every script and check the implementation lists as reading `FR-`, `UC-` or `TS-` identifiers (the technical specification names them), fed fixture `mixed`
- When each one runs through its public entry point
- Then `FR-CLCHECK-235-01` comes out whole (not `FR-CLCHECK-235`, not merged with `FR-CLCHECK-235-02`) and the sequential identifiers come out as before.
- Corner: a subject name with digits and hyphens (`FR-AB-2-235-01`) is read whole.

## Prompts, evaluations, documentation

### TC-014 Prompts give new identifiers the issue number and continue numbering
Covers: FR-ISSUEID-001, FR-ISSUEID-002, FR-ISSUEID-003, FR-ISSUEID-004, UC-ISSUEID-273-01, UC-ISSUEID-273-02. Level: end-to-end (evaluation of the stages).
- Given the spec, use case and technical specification evaluations on the `shop` fixture with issue number N, a subject holding sequential identifiers, and a request adding two requirements
- When the agent runs
- Then the new identifiers are `FR-CART-N-01` and `FR-CART-N-02`, the use case is `UC-CART-N-01` in a file `UC-CART-N-01-<slug>.md`, the technical ones `TS-CART-N-01`…; on a second run of the same issue the next one is `…-03`; test cases stay `TC-NNN`.
- Corner: a request that changes an existing requirement leaves it as `FR-CART-00X` and creates no new identifier for it.
- Checked by: review

### TC-015 Evaluations fail on wrong identifiers
Covers: FR-ISSUEID-011, UC-ISSUEID-273-06. Level: end-to-end (evaluation).
- Given the evaluation scenarios of the spec, use case and technical specification stages
- When an agent output uses `FR-CART-001`-style new identifiers, carries another issue's number, renumbers a fixture identifier, or drops one
- Then the scenario fails; it passes when new identifiers carry the evaluated issue number and every fixture identifier is still present with its text.
- Checked by: review

### TC-016 Common prompt rules state both forms
Covers: FR-ISSUEID-004, FR-ISSUEID-003. Level: review of the common rules of the stage prompts.
- Given the stage prompts after the change
- When a reviewer reads the common rules
- Then they state the issue-numbered form for new identifiers, the validity of sequential ones with no renumbering, and `TC-NNN` within the change.
- Checked by: review

### TC-017 Guides show the new form and keep the old one valid
Covers: FR-ISSUEID-012, UC-ISSUEID-273-07. Level: review.
- Given `core/docs/WORKFLOW.md`, `docs/FUNCTIONAL_SPECIFICATIONS.md` and every other guide or example that shows an identifier form (found by searching `FR-`, `UC-`, `TS-`)
- When a reader looks for how to write a new identifier
- Then each shows `FR-<SUBJECT>-<issue>-NN` and says sequential identifiers stay valid.
- Checked by: review

### TC-018 Update notes say nothing is renumbered
Covers: FR-ISSUEID-013, UC-ISSUEID-273-07. Level: review.
- Given `core/docs/UPDATING.md`
- When a project owner reads the notes for this release
- Then they say existing identifiers stay valid, nothing is renumbered, and only new identifiers take the issue-numbered form.
- Checked by: review

### TC-019 Changelog fragment
Covers: FR-ISSUEID-014. Level: review.
- Given `changelog.d/`
- When the fragment of this change is read (found by issue number 273, not as the latest)
- Then it says new identifiers carry their issue number, existing identifiers keep theirs, and the gates accept both forms.
- Checked by: review

# Identifiers numbered by their issue: technical specification

Functional specification: [functional.md](functional.md). Issue #273 (part of #127). Test cases: `docs/changes/2027-01-01-0039-issue-273-127-give-new-identifiers-the-number-of/testcases.md`.

## Tiers

- **Prompts (`core/prompts/`)**: affected. The common rules, `spec.md`, `usecases.md`, `techspec.md`; `testcases.md` keeps `TC-NNN` and is reworded only where it names the FR form.
- **Bash scripts (`core/bin/gates.sh`)**: affected. Every pattern that reads an `FR-`, `UC-` or `TS-` identifier. `core/bin/factory.sh`: the only reader is `requirement_ids` (line 335, through `gates.sh`) and a prompt sentence (line 336, "keep their FR- and UC- IDs"): no change. `lib.sh`, `priority-migration.sh`: their `FR-` mentions are comments naming old requirement IDs: not affected.
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected, reads no identifier.
- **Evaluations (`evals/`)**: affected. Three scenarios check identifiers; a new fixture-independent helper in `evals/lib.sh` is not needed.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/FUNCTIONAL_SPECIFICATIONS.md` (already lists the subject), `core/docs/UPDATING.md`, `changelog.d/273.md`.
- **Persistence, migrations, API contract, components**: not affected. No state is stored, one component, no contract, nothing hard to undo. Existing identifiers are never rewritten, so a project that updates has nothing to migrate.

## Design

### The identifier grammar (`core/bin/gates.sh`)

One place defines the two forms; every gate uses it.

- `ID_TOKEN='(FR|UC|TS)-[A-Z0-9][A-Z0-9-]*[A-Z0-9]'`: a maximal run of capitals, digits and hyphens after the prefix, not ending in a hyphen. A subject may start with a digit (`FR-2FA-001`, `FR-2FA-273-01`), so existing identifiers of such subjects stay valid; a pattern that requires a capital first breaks them (FR-ISSUEID-298-01). An identifier is always read as a whole token, so `FR-CLCHECK-235-01` is never cut at `-235` and `FR-CLCHECK-235-010` is a different token.
- `ID_TAIL='-([0-9]+-[0-9]{2,}|[0-9]{3})$'`: a token is an identifier when it ends with the issue-numbered tail (`-<issue>-NN`, `NN` at least two digits) or the sequential tail (`-NNN`). Subjects with digits and hyphens (`FR-AB-2-235-01`) work because the token is taken whole and only its end is tested.
- `id_tokens`: reads text on stdin, prints each token that is an identifier, whole, one per line: `grep -oE "$ID_TOKEN"` then `grep -E "^(FR|UC|TS)-.*$ID_TAIL"` (anchored on the token). `FR-CLCHECK-` without a number, `FR-CLCHECK-235` (no `NN`) and `FR-CLCHECK-0130` are not identifiers. Ambiguity: `FR-X-1-002` reads as the issue-numbered form (issue 1, `NN` 002, as `[0-9]+-[0-9]{2,}` is tried first and the whole token is matched); a sequential `FR-X-123` is three digits and no hyphen-digit pair inside, so it is sequential. A sequential ID cannot collide with an issue-numbered one of another subject because the prefix differs by the subject part; the grammar is read by the tail only.

### Definitions (`FR_DEFINITION`, `REQUIREMENT_DEFINITION`)

Both keep their markup prefix (table row, list item, heading) and replace the tail `FR-[A-Z0-9-]+-[0-9]{3}` by the token rule: the prefix pattern followed by `ID_TOKEN`, and the match is kept only when `id_tokens` accepts it. Implementation in bash: `definition_id <prefixes>` reads lines, for each line matching `^<markup>(<prefixes>)-` extracts the first token after the markup and prints it when it passes `id_tokens`. It replaces the two `grep -oE` pipelines (`requirement_ids`) and the `=~` of `requirement_entries`, so a definition is the first token, read whole (`FR-CLCHECK-235-01` in `### FR-CLCHECK-235-01`, `| FR-CLCHECK-235-01 |`, `- **FR-CLCHECK-235-01**: text`). `requirement_entries` computes the remainder after the token, so the `filled`/`empty` rule is unchanged.

### Gates

- `requirement_ids` (FR-ISSUEID-005, -007, -009): the same added-lines source; `definition_id FR` over it; `sort -u`. Editing the text of `FR-CLCHECK-008` keeps it a definition line, so it is still listed as modified; an added line citing an ID in prose is not.
- `gate_spec`: message `functional specs define no FR-<SUBJECT>-NNN requirement` becomes `functional specs define no requirement (FR-<SUBJECT>-NNN or FR-<SUBJECT>-<issue>-NN)`; TC-002 checks "define no requirement".
- `gate_usecases` (FR-ISSUEID-006): `grep -qE 'FR-[A-Z0-9-]+-[0-9]{3}'` becomes `id_tokens <"$f" | grep -q '^FR-'`.
- `gate_testcases` (FR-ISSUEID-007): `grep -q "$id" "$cases"` (a substring, which let `-010` satisfy `-01`) becomes membership in `id_tokens <"$cases"` with `grep -qxF`. `TC-[0-9]{3}` is unchanged.
- `requirements_kept`, `requirement_entries` (FR-ISSUEID-008): the id key is the whole token from `definition_id FR,TS`. The comparison in `requirements_kept` is already by exact field (`awk '$1 == id'`), and `seen` is matched with ` $id ` delimiters: no change.
- `review_checked_cases`, `gate_red`: read `TC-NNN` only: unchanged.
- `factory.sh:335`: `requirement_ids | tr '\n' ' '` keeps working, each ID whole.

### Prompts

- `core/prompts/common.md`, rule "Keep IDs stable": new `FR-<SUBJECT>-<issue>-NN`, `UC-<SUBJECT>-<issue>-NN` and `TS-<SUBJECT>-<issue>-NN`, `<issue>` the issue number of the run context, `NN` from `01` per change and subject, continuing after the highest one the change already used in the subject (read the change's own files: functional, use cases and technical specification of this subject for `-<issue>-`). Existing identifiers in either form keep form and number, valid everywhere, never renumbered; modifying an existing requirement keeps its ID; `TC-NNN` stays numbered within the change (FR-ISSUEID-001 to -004).
- `spec.md` (step 2): "Every requirement has an ID `FR-<SUBJECT>-<issue>-NN`" instead of `NNN`. `usecases.md`: `UC-<SUBJECT>-<issue>-NN-<slug>.md`. `techspec.md`: `TS-<SUBJECT>-<issue>-NN` mapped to the `FR-` IDs. `testcases.md`: no form is named beyond `FR-`/`UC-`; the new IDs are cited whole.
- Wording of prompts is checked by review, not by tests (testing rules).

### Evaluations

- `evals/scenarios/spec-clear-request`: the evaluated issue is 1 (`evals/lib.sh`), so new requirements are `FR-CART-1-01`…. Replace `contains ... 'FR-CART-00[5-9]'` by `'FR-CART-1-[0-9]{2}'` and add `lacks ... 'FR-CART-00[5-9]'`; keep the check that `FR-CART-001 .*adds an item` is still there, and check the four fixture IDs `FR-CART-001`…`004` each still present.
- `evals/scenarios/usecases-cite-requirements`: the fixture's new requirements are named by the scenario (`FR-CART-005`, `-006`): they are written into the fixture as `FR-CART-1-01`, `FR-CART-1-02` in the scenario's setup, the check greps those and `UC-CART-1-[0-9]{2}` in `$USECASE_DIR/README.md`, and the file names start with `UC-CART-1-`.
- `evals/scenarios/techspec-plans-within-paths`: `'TS-CART-[0-9]{3}'` becomes `'TS-CART-1-[0-9]{2}'`, with a check that no `TS-CART-[0-9]{3}` is created.
- `evals/scenarios/testcases-cover-every-requirement` and the other scenarios that only read fixture IDs: unchanged (sequential fixture IDs stay valid).
- Each failing behaviour of FR-ISSUEID-011 (sequential new IDs, another issue's number, a renumbered or dropped fixture ID) makes `check` fail.

### Documentation

- `core/docs/WORKFLOW.md`: line 11 `FR-<SUBJECT>-NNN` becomes `FR-<SUBJECT>-<issue>-NN` for new ones with a sentence that sequential identifiers stay valid; line 14 and the implement gate paragraph (line 42) say "FR or TS ID, in either form".
- `docs/FUNCTIONAL_SPECIFICATIONS.md`: the entry exists; the index text is kept. Other guides showing an identifier form are found by searching `FR-<`, `FR-SUBJECT`, `UC-<`, `TS-<` in `docs/*.md`, `README.md`, `skills/**` and `templates/**` (the search of this stage found none beyond the above); any found gets the same sentence.
- `core/docs/UPDATING.md`: under the notes for this release: existing identifiers stay valid, nothing is renumbered, only new ones take the issue-numbered form.
- `changelog.d/273.md`: `Step: minor`, `### Changes`: new identifiers carry their issue number, existing ones keep theirs, the gates accept both forms.

## Refactoring

Reason: `FR_DEFINITION` and `REQUIREMENT_DEFINITION` duplicate one tail pattern, and a third (`gate_usecases`) and a fourth (`requirement_entries`) repeat it; changing each would leave four copies to keep in step. Scope: only the identifier patterns of `gates.sh` become `ID_TOKEN`, `ID_TAIL`, `id_tokens`, `definition_id`. Risk: a gate that stops matching an existing form; covered by TC-011 (mixed subject) and the existing gate tests on sequential IDs, which stay unchanged.

## Files to change

- `core/bin/gates.sh`
- `core/prompts/common.md`, `core/prompts/spec.md`, `core/prompts/usecases.md`, `core/prompts/techspec.md`
- `evals/scenarios/spec-clear-request/scenario.sh`, `evals/scenarios/usecases-cite-requirements/scenario.sh`, `evals/scenarios/techspec-plans-within-paths/scenario.sh`
- `core/docs/WORKFLOW.md`, `core/docs/UPDATING.md`, `changelog.d/273.md`
- `tests/gates.test.sh` (tests, below)

## Test files per test case

- `tests/gates.test.sh` (extended; real git repository, real gate functions, fixture `mixed`): TC-001 to TC-013. TC-013 feeds fixture `mixed` to `requirement_ids` (which `factory.sh` line 335 prints for the test designer) and `requirements_kept`: the only readers in the factory.
- Checked by review: TC-014 to TC-019. The evaluations `evals/run.sh spec-clear-request usecases-cite-requirements techspec-plans-within-paths` prove TC-014 and TC-015 outside `tests/run.sh`.

## Digit-first subjects (issue #298)

Reason: the grammar above is already implemented with `[A-Z0-9]` in `core/bin/gates.sh` (lines 13 and 27); the specification said `[A-Z]` and no test used a digit-first subject. Scope: the pattern line of this file and tests; `core/bin/gates.sh` is not changed (not affected, already correct). Risk: none to behaviour; the tests fail if a later change narrows the first character. Other tiers (prompts, supervisor, evals, persistence, contract): not affected.

Test files (change folder `docs/changes/2027-01-01-0439-issue-298-127-273-guard-digit-first-subjects-in-i/testcases.md`), all in `tests/gates.test.sh` with fixture `digit`, calling `requirement_ids`, `gate_spec`, `gate_usecases`, `gate_testcases`, `requirements_kept` (implement gate): TC-001, TC-002, TC-003, TC-004, TC-005. TC-006 is checked by review (this file).

- **TS-ISSUEID-298-01** (pattern line of this file and the digit-first tests in `tests/gates.test.sh`): FR-ISSUEID-298-01.

## Technical IDs

- **TS-ISSUEID-001** (`ID_TOKEN`, `ID_TAIL`, `id_tokens`, `definition_id` in `gates.sh`, whole-token reading): FR-ISSUEID-009, FR-ISSUEID-010.
- **TS-ISSUEID-002** (`requirement_ids`, `gate_spec` message): FR-ISSUEID-005, FR-ISSUEID-009.
- **TS-ISSUEID-003** (`gate_usecases`): FR-ISSUEID-006.
- **TS-ISSUEID-004** (`gate_testcases` exact membership): FR-ISSUEID-007.
- **TS-ISSUEID-005** (`requirement_entries`, `requirements_kept` on whole IDs): FR-ISSUEID-008.
- **TS-ISSUEID-006** (common, spec, use case and technical specification prompts): FR-ISSUEID-001, FR-ISSUEID-002, FR-ISSUEID-003, FR-ISSUEID-004.
- **TS-ISSUEID-007** (the three evaluation scenarios): FR-ISSUEID-011.
- **TS-ISSUEID-008** (WORKFLOW.md, UPDATING.md, other guides, changelog fragment): FR-ISSUEID-012, FR-ISSUEID-013, FR-ISSUEID-014.

## Manual follow-ups

None: every path is in the code stages' allowed list.

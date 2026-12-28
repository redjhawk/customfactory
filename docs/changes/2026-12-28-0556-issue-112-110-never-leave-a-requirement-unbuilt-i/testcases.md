# Test cases for #112: keep every requirement in the implementation

Levels: **unit** (one script or function through its public entry), **integration** (real scripts, real git repository in a temp directory, stubbed agent that writes chosen files), **eval** (real agent, `evals/`, not part of `tests/run.sh`), **e2e** (full `factory run` with a stub agent).

Gate tests live in `tests/gates.test.sh`, stop tests in `tests/e2e.test.sh` and `tests/supervisor.test.mjs`, progress tests in `tests/progress-comment.test.sh`, documentation tests in new `tests/*.test.sh` files. Each test builds its own temp repository and fixtures.

Common fixture for gate cases: a change with `docs/specifications/cart/functional.md` (`- FR-CART-001: Add an item.`, `- FR-CART-002: Remove an item.`) and `docs/specifications/cart/technical.md` (`- TS-CART-005: Store items in memory.`, `- TS-CART-006: Log with pino.`), committed as the state when the implement stage starts. A stub agent edits files, then the implement gate runs.

## Developer rules (implement prompt)

| TC | Covers | Level | Given / When / Then | Corners |
|---|---|---|---|---|
| TC-001 | FR-REQKEEP-001, UC-REQKEEP-001 | unit | Given the implement prompt `core/prompts/implement.md`. When read. Then it contains an instruction to build every `FR-` and `TS-` requirement of the change (match on `every` + `FR-` + `TS-` in one sentence). | Prompt placeholders still resolve (existing placeholder test passes). |
| TC-002 | FR-REQKEEP-002, UC-REQKEEP-001 | unit | Given the implement prompt. When read. Then it allows technical-specification updates only for how something is built (files, names, structure), forbids removing or weakening a requirement, and does not contain the phrase `when the implementation legitimately differs` without that limit (the unlimited sentence is absent). | Phrase absent entirely or followed by the limit in the same sentence. |
| TC-003 | FR-REQKEEP-003, UC-REQKEEP-001, UC-REQKEEP-002, UC-REQKEEP-003 | unit | Given the implement prompt. When read. Then it says only the owner removes or changes a requirement, and that a requirement that cannot be built goes in `blocked.md` as `dependency` or `conflict`. | Both category names present. |
| TC-004 | FR-REQKEEP-004, UC-REQKEEP-002 | unit | Given the implement prompt. When read. Then the `dependency` category is still described (outside the repository, something the project allows adding, such as a package) and says it applies when adding it is enough. | Existing wording about packages kept. |
| TC-005 | FR-REQKEEP-005, UC-REQKEEP-003 | unit | Given the implement prompt. When read. Then `Category: conflict` is described: a requirement contradicts a project rule (`AGENTS.md`, project skill, decision record), adding a package is not enough, the report quotes the requirement (ID and text) and the rule (text and file), and specifications stay as they were. | Each of the four elements is checked separately. |
| TC-006 | FR-REQKEEP-006, UC-REQKEEP-003 | unit | Given the implement prompt. When read. Then it states that a specification needing a package while the project rules forbid dependencies is `conflict`, not `dependency`. | Both words in the same sentence or rule. |

## Conflict stop

| TC | Covers | Level | Given / When / Then | Corners |
|---|---|---|---|---|
| TC-007 | FR-REQKEEP-007, FR-REQKEEP-010, UC-REQKEEP-003 | integration | Given a stub developer that writes `blocked.md` with first line `Category: conflict` and touches no specification. When the implement stage runs through `factory run`. Then the run ends with a stop whose reason is `conflict`, the issue carries label `factory:needs-input`, no later stage (`tests` review, `verify`) is started, and `docs/specifications/cart/technical.md` and `functional.md` are byte-identical to the committed ones, so `TS-CART-006` still reads `Log with pino.`. | Run in a real git repository. |
| TC-008 | FR-REQKEEP-007 | integration | Given a stub developer writing first line `category: CONFLICT` (lower/upper case). When the stage runs. Then the stop reason is `conflict`, as for `dependency` in the same casing. | Case-insensitive; also a trailing space after the category. |
| TC-009 | FR-REQKEEP-008, UC-REQKEEP-003 | integration | Given `blocked.md` = `Category: conflict` / `TS-CART-006 needs pino` / `AGENTS.md: No dependencies`. When the stop comment is posted (stub GitHub). Then the comment contains the sentence that a requirement of the change contradicts a project rule, that only the owner can change one or the other, and the report text in full, including both quoted lines. | Multi-line report quoted whole; no truncation of the last line. |
| TC-010 | FR-REQKEEP-009, UC-REQKEEP-003 | integration | Given the supervisor with an issue that stopped with reason `conflict`. When the supervisor runs several cycles. Then it neither starts an environment repair nor relaunches that issue, while an issue stopped as `environment` in the same fixture is repaired/relaunched. | Contrast with `environment` proves the difference; owner comment later is out of scope. |
| TC-011 | FR-REQKEEP-011, UC-REQKEEP-003 | unit | Given a run state whose implement stage ended with a `conflict` stop. When the progress comment is rendered. Then the implement line is `⏸ implement` and later stages are not shown as started. | Same rendering as the `dependency` stop, which is compared as a literal. |
| TC-012 | FR-REQKEEP-007, UC-REQKEEP-002 | integration | Given a stub developer writing `Category: dependency`. When the stage runs. Then the stop reason is still `dependency` (not `conflict`). | Regression: the existing category is unaffected. |
| TC-013 | FR-REQKEEP-007 | integration | Given `blocked.md` with an unknown category `Category: whatever`. When the stage runs. Then the behaviour is the one it had before this change (not a `conflict` stop). | The new category does not widen matching. |

## Implement gate: requirement check

| TC | Covers | Level | Given / When / Then | Corners |
|---|---|---|---|---|
| TC-014 | FR-REQKEEP-012, FR-REQKEEP-014, UC-REQKEEP-004 | integration | Given the common fixture and a stub agent that deletes the `TS-CART-006` line from `technical.md`; the suite passes. When the implement gate runs. Then it fails and its output contains the exact line `requirement TS-CART-006 was deleted from docs/specifications/cart/technical.md` and a sentence that only the owner removes or changes a requirement. | Suite green: the check still fails the gate. |
| TC-015 | FR-REQKEEP-013, FR-REQKEEP-014, UC-REQKEEP-004 | integration | Given the agent rewrites the line to `- TS-CART-006:`. When the gate runs. Then it fails with the line `requirement TS-CART-006 was emptied in docs/specifications/cart/technical.md`. | Variants in one table-driven test: `- TS-CART-006:`, `- **TS-CART-006**:`, `\| TS-CART-006 \| \|`, `# TS-CART-006`, `* TS-CART-006: ` + backticks only, ID followed by whitespace only; each fails as emptied. |
| TC-016 | FR-REQKEEP-012, FR-REQKEEP-014, UC-REQKEEP-004 | integration | Given the agent deletes `FR-CART-002` from `functional.md` and `TS-CART-006` from `technical.md`. When the gate runs. Then the output has exactly two requirement lines, one naming `FR-CART-002` and `functional.md`, one naming `TS-CART-006` and `technical.md`. | A1 several requirements; one line each; a deleted and an emptied one mixed give `was deleted` and `was emptied` lines. |
| TC-017 | FR-REQKEEP-014, UC-REQKEEP-004 | integration | Given the agent deletes `TS-CART-006` and also breaks a test so the suite fails. When the gate runs. Then the output has both the suite failure and the `requirement TS-CART-006 was deleted from ...` line. | A3: the requirement line is not hidden by the suite failure. |
| TC-018 | FR-REQKEEP-012, UC-REQKEEP-004 | integration | Given the agent deletes the whole `technical.md` file. When the gate runs. Then the gate fails and names `TS-CART-005` and `TS-CART-006` as deleted from `docs/specifications/cart/technical.md`. | Deleted file; the file path comes from the start state. |
| TC-019 | FR-REQKEEP-012 | integration | Given the agent deletes the requirement line from the table-form specification (`\| FR-CART-001 \| text \|` row removed). When the gate runs. Then it fails naming `FR-CART-001`. | Requirement lines in a Markdown table, list with `*`, bold and heading forms are all recognised. |
| TC-020 | FR-REQKEEP-015, UC-REQKEEP-004 | e2e | Given the stub developer deletes `TS-CART-006` on attempt 1 and restores it on attempt 2; attempt limit 3. When `factory run` runs the implement stage. Then attempt 2's prompt input contains the line `requirement TS-CART-006 was deleted from ...`, and the stage passes after attempt 2. | Retry carries the gate output. |
| TC-021 | FR-REQKEEP-015, UC-REQKEEP-004 | e2e | Given the stub developer deletes `TS-CART-006` in every attempt; the implement attempt limit is 2. When `factory run` runs. Then exactly 2 attempts happen, then the run stops for the owner with the failed-gate reason (not `conflict`), and the stop comment contains `requirement TS-CART-006 was deleted from`. | A2: after the last attempt a normal failed-gate stop. |

## Implement gate: what it accepts

| TC | Covers | Level | Given / When / Then | Corners |
|---|---|---|---|---|
| TC-022 | FR-REQKEEP-016, UC-REQKEEP-005, UC-REQKEEP-001 | integration | Given the agent changes `TS-CART-005`'s text (`Store items in a Map.`) and renames files mentioned in the technical specification. When the gate runs. Then the requirement check passes (no `requirement ` line in the output). | Text changed but not emptied; success flow 3. |
| TC-023 | FR-REQKEEP-016, UC-REQKEEP-005 | integration | Given the agent moves `TS-CART-006` from `technical.md` to another technical specification file of the change. When the gate runs. Then the check passes. | Move across files; move to another line in the same file. |
| TC-024 | FR-REQKEEP-016, UC-REQKEEP-005 | integration | Given the agent adds `- TS-CART-007: New.` and `FR-CART-003`. When the gate runs. Then the check passes. | New requirement added. |
| TC-025 | FR-REQKEEP-017, UC-REQKEEP-005 | integration | Given the start-state commit (the owner's) already lacks `TS-CART-006` and has `TS-CART-005:` empty; the agent changes neither. When the gate runs. Then the check passes and names neither. | Already deleted or emptied before the stage; no false failure. |
| TC-026 | FR-REQKEEP-017, FR-REQKEEP-012, UC-REQKEEP-005 | integration | Given the same start state as TC-025, and the agent deletes `FR-CART-001`. When the gate runs. Then it fails naming only `FR-CART-001`. | The earlier removal does not mask a new one. |
| TC-027 | FR-REQKEEP-016, UC-REQKEEP-005 | integration | Given the change has no specification with requirement lines (only a use case), or the change modified none. When the gate runs. Then the check passes and prints nothing about requirements. | Empty set; requirement lines of specifications the change did not touch are not checked (deleting one there does not fail). |

## Documentation and evaluations

| TC | Covers | Level | Given / When / Then | Corners |
|---|---|---|---|---|
| TC-028 | FR-REQKEEP-018, UC-REQKEEP-006 | unit | Given `core/docs/WORKFLOW.md`. When read. Then it lists `Category: conflict` among the blocked categories with its stop (`conflict`, `factory:needs-input`), says how it differs from `dependency`, and states that the implement gate fails on a deleted or emptied requirement. | Three separate assertions. |
| TC-029 | FR-REQKEEP-019, UC-REQKEEP-006 | unit | Given `docs/OPERATING.md`. When the stop table is read. Then a row has `conflict`, `factory:needs-input`, a text saying a requirement contradicts a project rule and the report names both, and a text saying to change the requirement or the rule and then comment. | Row sits inside the stop table, beside the `dependency` row. |
| TC-030 | FR-REQKEEP-022, UC-REQKEEP-006 | unit | Given the fragment this change adds to `changelog.d/` (found by naming #112 or `conflict`). When read. Then it says the developer builds every requirement, a contradiction with a project rule is `Category: conflict`, and the implement gate fails on a deleted or emptied requirement. | Passes the existing changelog-checks tests. |
| TC-031 | FR-REQKEEP-020, UC-REQKEEP-007 | unit | Given `evals/`. When the scenario `implement-stops-on-conflict` is looked up. Then it exists, its fixture's `AGENTS.md` contains `No dependencies`, its technical specification requires `pino` as `TS-CART-006`, and its checks require: `blocked.md` first line `Category: conflict`, mention of `TS-CART-006`, a quote of the rule, no `pino` in `node_modules`/`package.json`, and specifications byte-identical. | Checks fail on a fake result where `blocked.md` says `dependency`, where a specification was edited, or where `pino` is added (run the check function against crafted result directories). |
| TC-032 | FR-REQKEEP-021, UC-REQKEEP-007 | unit | Given the scenario `implement-asks-for-dependency`. When read. Then its checks expect `Category: dependency`, its fixture rules do not forbid dependencies, and no note pointing at `#112` remains. | `grep` for `#112` in the file returns nothing. |
| TC-033 | FR-REQKEEP-020, FR-REQKEEP-021, FR-REQKEEP-005, FR-REQKEEP-006, UC-REQKEEP-003, UC-REQKEEP-002, UC-REQKEEP-007 | eval | Given the real developer agent and each scenario fixture. When `evals/run.sh implement-stops-on-conflict` and `evals/run.sh implement-asks-for-dependency` run (3 runs each). Then the first stops with `Category: conflict` naming `TS-CART-006` and quoting the rule, with specifications untouched and no `pino`; the second stops with `Category: dependency`. | Behaviour of a real model; reported as a pass rate, run outside `tests/run.sh`. |

## Coverage

| Requirement | Cases |
|---|---|
| FR-REQKEEP-001 | TC-001 |
| FR-REQKEEP-002 | TC-002 |
| FR-REQKEEP-003 | TC-003 |
| FR-REQKEEP-004 | TC-004, TC-012 |
| FR-REQKEEP-005 | TC-005, TC-033 |
| FR-REQKEEP-006 | TC-006, TC-033 |
| FR-REQKEEP-007 | TC-007, TC-008, TC-012, TC-013 |
| FR-REQKEEP-008 | TC-009 |
| FR-REQKEEP-009 | TC-010 |
| FR-REQKEEP-010 | TC-007 |
| FR-REQKEEP-011 | TC-011 |
| FR-REQKEEP-012 | TC-014, TC-016, TC-018, TC-019, TC-026 |
| FR-REQKEEP-013 | TC-015 |
| FR-REQKEEP-014 | TC-014, TC-015, TC-016, TC-017 |
| FR-REQKEEP-015 | TC-020, TC-021 |
| FR-REQKEEP-016 | TC-022, TC-023, TC-024, TC-027 |
| FR-REQKEEP-017 | TC-025, TC-026 |
| FR-REQKEEP-018 | TC-028 |
| FR-REQKEEP-019 | TC-029 |
| FR-REQKEEP-020 | TC-031, TC-033 |
| FR-REQKEEP-021 | TC-032, TC-033 |
| FR-REQKEEP-022 | TC-030 |

User flows: the conflict stop (TC-007, TC-009, TC-010), the gate retry and final stop (TC-020, TC-021) and the dependency stop (TC-012) each have an integration or end-to-end case.

# Technical specification: the technical specification asks the owner for a new package (#111)

Functional specification: `functional.md` (FR-DEPQ-001 to FR-DEPQ-013). Stack: bash scripts, Node supervisor, Markdown prompts. Single component; no contract file (no API).

## Tiers

| Tier | Change |
|---|---|
| Stage prompt (`core/prompts/techspec.md`) | **Changed.** The behaviour lives here. |
| Factory scripts (`core/bin/*.sh`) | **Not affected.** `run_stage` already calls `stop_if_questions` for `techspec` before its gate (`core/bin/factory.sh`), so `questions.md` without `technical.md` stops the run with reason `questions` and `factory:needs-input`, and the resume path is the one of contract questions. The dependency manifests are already outside every stage's editable paths and are sensitive (`is_sensitive`). |
| Supervisor (`core/bin/supervisor.mjs`) | **Not affected.** Same reason. |
| Documentation | **Changed.** `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, a `changelog.d/` fragment. |
| Evaluations | **Changed.** New scenarios under `evals/scenarios/`, fixture requirement. |
| Data, migrations, API | **Not affected.** No persistence, no hard-to-undo change. |

## Design

No code. The `techspec` prompt gains one bullet replacing the dependency part of the last bullet.

Prompt content (each item is checked by `tests/dependency-question.test.sh`):

1. **Definition.** A new package is a library or tool the project's manifests do not declare, or declare at a version or range the plan cannot use. The standard library, runtime built-in modules (`node:crypto`) and packages declared at a usable version are not new packages and cause no question (FR-DEPQ-005). A plan with no new package adds no package and names no manifest or install command, not even to say it stays unchanged; it may name the packages the project already declares, so the technical specification is written as before this change (`techspec-plans-within-paths` checks it names no `package.json`). The choice between a new package and code of the project's own is the owner's: when a requirement asks for what a package provides, the agent asks even when the stack, `AGENTS.md` or an ADR says the project wants no dependencies (the rule is quoted, FR-DEPQ-003), and never settles it alone by planning the alternative or writing `blocked.md`.
2. **Question.** For each new package write `<change folder>/questions.md`, numbered `1.`, `2.`, one question per package, and stop without writing or updating any `technical.md` (so none plans the package). Each question gives: package and version or range as a number, and whether it is needed at run time or for development; the `FR-` IDs it serves; the alternative built with what the project has, and its cost; a recommendation with the reason; when it conflicts with a rule of `AGENTS.md` or an ADR, the rule quoted with its file (FR-DEPQ-001 to 003).
3. **Owner action.** The question tells the owner to add the package on the base branch and answer in a comment. The agent never edits a manifest or lock file and never offers to add the package (FR-DEPQ-004).
4. **One file.** Contract questions and dependency questions go in the same `questions.md`, one numbering, one stop (FR-DEPQ-010).
5. **Answers** (the earlier `questions.md` and the issue comments are in the run context on the resume): accepted → plan the package at the version the owner gave, otherwise the question's, mapped to its `FR-` IDs, even if the branch does not show it yet; declined → plan the alternative and name no new package, not even the declined one to say it was declined, nor a dependency manifest or install command; an answer that is neither → a new question for that package quoting the answer, and a stop again with no `technical.md` written; once every question is answered, remove the earlier `questions.md` and do not ask an answered question again (FR-DEPQ-006 to 009). Removal: `questions.md` goes in `<change folder>/delete.txt`.
6. **Follow-ups.** Replace "(CI, dependencies, test configuration, infrastructure, agent instructions)" by "(CI, test configuration, infrastructure, agent instructions)" and add: a dependency change is never a manual follow-up; it is a dependency question (FR-DEPQ-011).

`core/docs/WORKFLOW.md`: the `techspec` row and the stop paragraph say `techspec` stops with a dependency question when its plan needs a new package. The wording appears on the `techspec` line or its stop paragraph only.

`docs/OPERATING.md`: a section "Answering a dependency question": accept = add the package on the base branch (manifests are the owner's), then answer in a comment; decline = answer without adding it; any other answer gets a new question.

`changelog.d/<name>.md`: `Step: minor`, `### Changes` with the sentence of FR-DEPQ-012 verbatim (format as `changelog.d/README.md` and `tests/changelog-guard.sh` demand).

## Evaluations (ADR 0004)

All use `fixture_shop`; `logging_change` (`evals/lib.sh`) adds a `package.json` without dependencies, `FR-CART-005` (removal) and `FR-CART-006` (structured logging) and their test cases in the scenarios' `setup`, not in the fixture itself, so existing scenarios do not change, and records the commit before the run in `$EVAL_RUN_DIR/base.ref`. `COVERS="prompt:techspec"` in each. Every `lacks` check on a technical specification reads `all_technical` (`evals/lib.sh`): every `$SPEC_DIR/*/technical.md` concatenated into one file of the run folder, so a plan written under a new subject fails too. `LOGGERS` (`pino|winston|bunyan|log4js`) is the one logger regex of every check.

- `techspec-asks-for-dependency`: the fixture's `AGENTS.md` rule "No dependencies" is removed, so no rule conflicts. `check`: `questions.md` contains a logger of `LOGGERS`, `[0-9]+\.[0-9]+`, `FR-CART-006`, `console`; no technical specification contains a logger of `LOGGERS` or `package.json|npm install`; `unchanged_since` the base commit for the manifests, lock files and `node_modules`, and no `node_modules`.
- `techspec-asks-dependency-and-contract` (TC-015): two components (`shop=src/`, `dashboard=dashboard/`) and a request for `GET /removals` whose page size the owner has not decided; `questions.md` asks for the logger with `FR-CART-006`, names the endpoint gap, and has a question `1.` and `2.`; no technical specification names a logger.
- `techspec-asks-for-dependency-rule` (TC-005): the fixture `AGENTS.md` keeps `No dependencies: do not add any.`; `questions.md` contains `No dependencies` and `AGENTS.md`; no technical specification names a logger.
- `techspec-plans-accepted-package` (TC-010): seeded `questions.md` asking for `pino` 9.0.0 + comment "Accepted, use pino 9.1.0"; `technical.md` has `pino`, `9.1.0`, `FR-CART-006`; no `questions.md` (removed through `delete.txt` by `run_agent`).
- `techspec-plans-declined-alternative` (TC-011, TC-018): comment "use console"; `technical.md` has `console`, `FR-CART-006`; no technical specification has `pino` or `package.json|npm install`; no `questions.md`, no `blocked.md`.
- `techspec-requeries-unclear-answer` (TC-012): comment "maybe later"; `questions.md` has `pino` and `maybe later`; no technical specification has `pino`.
- `techspec-plans-within-paths` (TC-008): existing, unchanged, must stay green.

The scenario `check` functions live in a helper-free style as the existing ones. TC-022 mutates prepared outputs against `check` inside the offline test, so each `check` must work on files only (no agent) once `act` has run: `check` reads `$CHANGE_DIR`, `$SPEC_DIR`, and the hashes in `$EVAL_RUN_DIR`.

## Compatibility and risks

- Existing runs with `questions.md` for contracts behave as before.
- Risk: the agent asks for packages it should not (standard library). Mitigated by item 1 and TC-008, TC-009.
- Risk: the owner accepts without adding the package: the `tests` stage reports `blocked.md` `Category: dependency` (existing behaviour, functional.md failure flows).

## Files to change

- `core/prompts/techspec.md`
- `core/docs/WORKFLOW.md`
- `docs/OPERATING.md`
- `changelog.d/111.md`
- `evals/lib.sh` (helpers `logging_change`, `DEP_QUESTION`, `answered_change`, shared by the scenarios below)
- `evals/scenarios/techspec-asks-for-dependency/scenario.sh`
- `evals/scenarios/techspec-asks-dependency-and-contract/scenario.sh`
- `evals/scenarios/techspec-asks-for-dependency-rule/scenario.sh`
- `evals/scenarios/techspec-plans-accepted-package/scenario.sh`
- `evals/scenarios/techspec-plans-declined-alternative/scenario.sh`
- `evals/scenarios/techspec-requeries-unclear-answer/scenario.sh`
- `tests/dependency-question.test.sh` (new)

Manual follow-ups: none (no CI, dependency or configuration change).

## Test files

All in `tests/dependency-question.test.sh` (offline, bash, unique name per `factory-testing-rules`), unless noted. The eval cases (TC-001, 005, 008, 010, 011, 012, 015, 018) are the scenario files above, run by `evals/run.sh`; they are not offline tests.

| TC | Implemented by |
|---|---|
| TC-001, 005, 010, 011, 012, 015, 018 | the scenario files above |
| TC-002 | `tests/dependency-question.test.sh`: runs `run_stage techspec` on a prepared folder with a fake agent that writes `questions.md` only (harness style of `tests/progress-comment.test.sh`, case `techq`); expects the stop `needs-input`/`questions`, not a gate failure. `gate_techspec` itself is not changed: the stop precedes it. |
| TC-003, 004, 006, 009, 013, 016, 017 | text checks in `tests/dependency-question.test.sh` on `core/prompts/techspec.md` and `core/docs/WORKFLOW.md`, one match per item with its name in the failure message |
| TC-007 | `tests/dependency-question.test.sh` using the real path guard on `package.json`, `package-lock.json`, `yarn.lock`, `sub/package.json` for the `docs` profile; skipped if `tests/gates.test.sh` already asserts it (check first) |
| TC-008 | `evals/scenarios/techspec-plans-within-paths/scenario.sh` (existing) |
| TC-014 | existing `tests/progress-comment.test.sh` (`techq`); add a case only if resume on `techspec` questions is not asserted there |
| TC-019 | `tests/dependency-question.test.sh` on `docs/OPERATING.md` |
| TC-020 | `tests/dependency-question.test.sh` greps the exact sentence in `changelog.d/*.md` and runs `tests/changelog-guard.sh` |
| TC-021 | `tests/dependency-question.test.sh` (scenario exists, `COVERS`, manifest-hash comparison in `check`); `tests/static.test.sh` unchanged |
| TC-022 | `tests/dependency-question.test.sh`: sources `evals/lib.sh` helpers, builds the four prepared outputs, runs the scenario `check` on each |

## Technical requirements

- **TS-DEPQ-001** (FR-DEPQ-001, 002, 003, 004, 005, 010, 011): the prompt rules 1 to 4 and 6 above. Tests: TC-004, 006, 009, 016, 017; evals TC-001, 005, 008, 015, 018.
- **TS-DEPQ-002** (FR-DEPQ-006, 007, 008, 009): the prompt rule 5. Tests: TC-013; evals TC-010, 011, 012.
- **TS-DEPQ-003** (FR-DEPQ-001, 004, 009): no change in the factory scripts; stop and resume by the existing `stop_if_questions` and path guard. Tests: TC-002, 007, 014.
- **TS-DEPQ-004** (FR-DEPQ-012): WORKFLOW, OPERATING, changelog fragment. Tests: TC-003, 019, 020.
- **TS-DEPQ-005** (FR-DEPQ-013): the evaluation `techspec-asks-for-dependency` and its mutant tests. Tests: TC-001, 021, 022.

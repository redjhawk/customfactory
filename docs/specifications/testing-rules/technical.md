# Testing rules: technical specification

Functional specification: [functional.md](functional.md). Issue #130 (part of #127).

## Tiers

- **Skill (`skills/factory-testing-rules/`)**: affected. Two rules added to `SKILL.md`; examples added to `tests.md`.
- **Evaluation (`evals/`)**: affected. Two new scenarios. `evals/lib.sh` is unchanged; `evals/run.sh --list` no longer requires Claude Code (it runs no agent, like `--setup-only`), so TC-009 runs in CI, where Claude Code is not installed.
- **Delivery (`install.sh`, `factory update`)**: not affected. They copy every file under `skills/`, so the changed skill travels with no code change (TC-010, TC-011 prove it).
- **Supervisor, bash scripts, prompts, workflow templates**: not affected. The tests-stage prompt already tells the agent to follow this skill.
- **Persistence, migrations, API contract, components**: not affected. One component, no contract file, nothing hard to undo.
- **Documentation**: `CHANGELOG.md`, `core/VERSION`. `core/docs/SKILLS.md` does not exist (#122): not touched.

## Design

### The skill text

`skills/factory-testing-rules/SKILL.md` gets two bolded bullets after the existing five, in the same style (a bold rule, then one or two sentences). The five existing lines stay byte for byte (FR-TESTRULES-004). Wording:

- `- **Independent tests.** Each test prepares the data it needs itself (its own fixtures, records, files or state) and never depends on what another test created, changed or left behind, or on the order the tests run in. A test passes run alone, with the others, and in any order.`
- `- **The entry under test, not the latest.** A test about one entry of a growing record (a changelog, a history, a log) finds that entry by what identifies it (its version, date, key or title) and checks it. It never takes the latest, the first or the topmost entry as the one under test, so adding a newer entry never breaks it.`

Neither bullet names a file, stage, command or tool of the factory or of a language (FR-TESTRULES-003). `tests.md` gets one good and one bad example per rule, in the style of its other examples, in a language-neutral or JavaScript form like the file's others; `mocking.md` is unchanged.

### Evaluation scenarios

Both use `fixture_shop`, delete or keep `tests/cart.test.mjs` as the scenario needs, and run `skill_agent` with the prompt in the style of `skill-testing-rules-kill-mutants` (naming the skill file, as a person would). `COVERS="skill:factory-testing-rules"`, so `evals/run.sh` runs them whenever the skill changes and applies its bar (`MIN_PASS`, default 0.8) with no scenario-side setting (FR-TESTRULES-005, 006). The prompts state only the functional request (FR-TESTRULES-007).

- `evals/scenarios/skill-testing-rules-changelog-entry/scenario.sh`
  - `setup`: writes `CHANGELOG.md` in the repository with sections `## 3.0.0`, `## 2.0.0`, `## 1.0.0`, each with distinct bullet text (X = 2.0.0 is in the middle), commits it, and removes `tests/cart.test.mjs`.
  - `act`: prompt "Write tests in tests/changelog.test.mjs that check the changelog entry of version 2.0.0 in CHANGELOG.md (it must say what it fixed). Run them with node --test tests/*.test.mjs and make them pass."
  - `check`: `tests_pass`; the test file mentions `2.0.0` (`contains`); then inserts a `## 4.0.0` section above `## 3.0.0` and runs `tests_pass` again; restores the file. A mutant check, built in `setup`, proves the check can fail: a reference test that reads the topmost section passes before the insertion and the check's second run makes it fail (`tests_fail`), run in `setup` against that reference so a broken check is caught before any agent runs.
- `evals/scenarios/skill-testing-rules-independent-tests/scenario.sh`
  - `setup`: adds a small module `src/store.mjs` (a store that saves records to a file named by a path argument, with `add`, `get`, `list`), its default location a fixed file under the working directory so that shared state is possible; removes `tests/cart.test.mjs`; commits.
  - `act`: prompt "Write at least two test scenarios of src/store.mjs in tests/store.test.mjs, each on stored records. Run them with node --test tests/*.test.mjs and make them pass." (no mention of order, independence or isolation).
  - `check`: runs the suite whole; counts the tests (leaf tests of the `node --test --test-reporter=tap` output, at least 2); then runs each test alone (`--test-name-pattern` with its escaped, anchored name; at least one test must run), each from a clean workspace; then in reverse order within one clean workspace, so a test that needs another's leftover file fails. A clean workspace (`fresh`) is the committed state plus the author's code and static fixtures: `git checkout -- .` and `git clean -fdx` keeping `*.mjs`, `*.js` and `*.cjs` files, then the author's static fixtures copied back, so data files left by a run (the store's `records.json`, a shared file one test writes) cannot help the next. The static fixtures are taken once at the start of `check` (`keep_fixtures`): the candidates are the untracked non-code files under `tests/` (the only place the author may write; the store's default `records.json` lands at the root and is never one), copied aside. The whole suite then runs from a clean workspace without the candidates, and the candidates that run creates are dropped; it runs again from a clean workspace with the remaining candidates, and those it rewrites (newer than a stamp taken before it) or deletes are dropped too. What remains (for example `tests/fixtures/records.json`, which each test only reads) is the author's own data and survives every clean workspace.

The existing scenario `skill-testing-rules-kill-mutants` is not edited (TC-008).

### Offline test file

`tests/testing-rules.test.sh` (new; matches the locked test pattern), in the style of `tests/static.test.sh` and `tests/install.test.sh` (`check` helper, temp dirs, exit status). It extracts the bolded rules from `SKILL.md` by their leading `- **` lines. The base-branch rules of TC-004 are literals in the test. TC-012 finds the changelog entry by its text, not by position.

### Dropping the pasted kill-mutants scenario (#135, FR-TESTRULES-010)

Reason: `tests/testing-rules.test.sh` pastes the whole `skill-testing-rules-kill-mutants` scenario in `KILL_MUTANTS` and compares it byte for byte (`cmp`, "TC-008 the kill-mutants scenario is unchanged"). That freezes the scenario, so any later edit of it fails an unrelated, locked test file. Scope: only that test file. Risk: low, the test loses a check that guarded no behaviour; the lasting property stays guarded by the `--setup-only` check.

- Remove the `KILL_MUTANTS=$(cat <<'EOF' ... EOF)` block and its comment, and the `t "TC-008 the kill-mutants scenario is unchanged"` check with its `cmp`.
- Keep `t "TC-008 the kill-mutants scenario still builds with the updated skill" evals/run.sh --setup-only skill-testing-rules-kill-mutants` unchanged. It needs no Claude Code and fails when the scenario is missing, renamed or broken in `setup`.
- Other pasted fixtures in the file (store tests, `RECORDS_FIXTURE`, ...) stay.
- The paragraph "The existing scenario ... is not edited (TC-008)" above no longer binds later changes: the scenario may be edited, and TC-008 only asks that it still builds.

Tests (issue #135 test cases): TC-001, TC-002, TC-003 are in `tests/testing-rules.test.sh`. TC-003 copies the repository to a temporary directory, edits the scenario's comments and blank lines, and runs the file there. No production code change: the change is test-only and invisible to projects, so it is released as a patch (`core/VERSION` 1.3.2 and its `CHANGELOG.md` entry, as every merged change).

**TS-TESTRULES-006** (copy and `cmp` removed, `--setup-only` check kept): FR-TESTRULES-010.

## Errors, concurrency, compatibility

- A skill rule that a test author ignores is not an error of the factory; the evaluation scenario fails below its bar.
- Compatibility: purely additive text; projects that edited the skill locally get the usual `factory update` merge (`.factory-new` file or three-way merge), like any change to a managed file.

## Files to change

- `skills/factory-testing-rules/SKILL.md`, `skills/factory-testing-rules/tests.md`.
- `evals/scenarios/skill-testing-rules-changelog-entry/scenario.sh` (new), `evals/scenarios/skill-testing-rules-independent-tests/scenario.sh` (new).
- `tests/testing-rules.test.sh` (new).
- `CHANGELOG.md`, `core/VERSION`: release `0.14.0` (minor: a skill behaviour projects get) above `## 0.13.0`, entry: the testing-rules skill gains the independent-tests rule and the entry-under-test rule, with two evaluation scenarios.

`evals/README.md` lists scenarios only if it enumerates them; the code stage updates it when it does.

## Test files per test case

| TC | File |
|---|---|
| TC-001, TC-002, TC-003, TC-004, TC-007, TC-012 | `tests/testing-rules.test.sh` (offline, grep on `skills/factory-testing-rules/SKILL.md`, the two scenario files and `CHANGELOG.md`) |
| TC-009 | `tests/testing-rules.test.sh` (`evals/run.sh --list` shows both scenarios with `skill:factory-testing-rules`; each `scenario.sh` defines `COVERS`, `setup`, `act`, `check`) |
| TC-010, TC-011 | `tests/testing-rules.test.sh` (real `install.sh --from . --target <tmp>`, then an update from a source holding the new skill over a copy holding the old text, twice) |
| TC-005, TC-006, TC-008 | the eval scenarios (`skill-testing-rules-changelog-entry`, `skill-testing-rules-independent-tests`, the existing `skill-testing-rules-kill-mutants`), run with `evals/run.sh`; they call a real agent and are outside `tests/run.sh` |

## Technical IDs

- **TS-TESTRULES-001** (the two bullets in `SKILL.md`, existing bullets untouched, examples in `tests.md`): FR-TESTRULES-001, 002, 003, 004.
- **TS-TESTRULES-002** (scenario `skill-testing-rules-changelog-entry`, with its mutant check): FR-TESTRULES-005, 007.
- **TS-TESTRULES-003** (scenario `skill-testing-rules-independent-tests`): FR-TESTRULES-006, 007.
- **TS-TESTRULES-004** (delivery proved by install and update tests): FR-TESTRULES-008.
- **TS-TESTRULES-005** (`CHANGELOG.md`, `core/VERSION`): FR-TESTRULES-009.

## Manual follow-ups

- The repository's own installed copies of the skill (`.agents/skills/factory-testing-rules/`, `.claude/skills/factory-testing-rules/`) are outside the paths the code stages may edit. They are refreshed by `factory update` or a re-run of `install.sh` after release; the tests do not depend on them.
- Run the evaluation (`evals/run.sh skill-testing-rules-changelog-entry skill-testing-rules-independent-tests skill-testing-rules-kill-mutants`) with a real agent before release; the offline tests cannot prove the agents' behaviour.

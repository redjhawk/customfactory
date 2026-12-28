# Keep every requirement in the implementation: technical specification

Functional specification: [functional.md](functional.md). Issue #112 (part of #110). Test cases: `docs/changes/2026-12-28-0556-issue-112-110-never-leave-a-requirement-unbuilt-i/testcases.md`.

## Tiers

- **Prompts (`core/prompts/implement.md`)**: affected. Developer rules and the `conflict` category.
- **Bash scripts (`core/bin/factory.sh`, `core/bin/gates.sh`)**: affected. A `conflict` branch in `handle_blocked`; a requirement check in `gate_green`.
- **Supervisor (`core/bin/supervisor.mjs`), progress (`core/bin/progress.sh`), `lib.sh`**: not affected. A `conflict` stop reason is in neither `REPAIRED` nor `RETRIED`, so `decide` already answers `needs the owner (conflict)` (FR-REQKEEP-009). `stop_outcome` maps unknown reasons to `stopped`, which renders `⏸ implement` (FR-REQKEEP-011). Tests TC-010 and TC-011 pin both.
- **Evaluations (`evals/`)**: affected. One new scenario; the other already adjusted.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, a `changelog.d/` fragment.
- **Persistence, migrations, API contract, components**: not affected. No state is stored; one component, no contract; nothing hard to undo.

## Design

### Implement prompt (`core/prompts/implement.md`)

- Replace the last bullet ("Keep the technical specification true: update it when the implementation legitimately differs.") with rules: build every `FR-` and `TS-` requirement of the change; update the technical specification only for how something is built (files, names, structure), never to remove, empty or weaken a requirement in any specification; only the owner removes or changes a requirement; a requirement that cannot be built goes in `blocked.md`, never left unbuilt. The phrase "legitimately differs" is not kept.
- `Category: dependency`: keep the wording, add "use it when adding what is missing, which the project allows, is enough to build the requirement".
- New bullet `Category: conflict`: a requirement contradicts a project rule (`AGENTS.md`, a project skill, a decision record), so adding a package would not be enough. Report: the requirement (ID and text), the rule (text and file). Leave every specification as it was. A specification that needs a package while the rules forbid dependencies is `conflict`, not `dependency`.

### Conflict stop (`handle_blocked` in `core/bin/factory.sh`)

- After the `dependency` branch add: when the stage is `implement` (the other stages' categories are unchanged) and the report matches `^Category:[[:space:]]*conflict` (case-insensitive, trailing text allowed, like the others), call `restore_specifications`, then `stop_for_user needs-input conflict "<message>"`. Message: "<Who> reports that a requirement of the change contradicts a project rule. Only the owner can change one or the other:", the report `$blocked` in full, then "Change the requirement or the rule on `<base branch>`, then answer here: the run resumes at `<stage>`." (FR-REQKEEP-007, -008).
- `restore_specifications` (in `factory.sh`, near `handle_blocked`): `ref=$(implement_start)`; when empty, do nothing. For each path of `git diff --name-only "$ref" -- "$SPEC_DIR"` that exists in `$ref` (`git cat-file -e`), `git checkout "$ref" --` it. This makes FR-REQKEEP-010 hold whatever the agent did, so the stop is deterministic. Added specification files are kept.
- The matching is exact on the prefix, so `Category: whatever` still falls through to `blocked-env` (TC-013). The environment-to-dependency rewrite is unchanged.
- Update the category list in the comment above `handle_blocked`. `stop_for_user`'s default next-step text ("Answer in a comment to resume it.") fits; no change.

### Implement gate (`gate_green` in `core/bin/gates.sh`)

`gate_green` keeps its lock and test-file checks, which return early as today. At its end replace `run_all_tests` by:

```
rc=0
run_all_tests || rc=1
requirements_kept || rc=1
return $rc
```

The requirement lines come last so the `tail -60` of the retry feedback and the stop comment keep them when the suite output is long (TC-017, TC-020, TC-021). The retry feedback in `factory.sh` already carries the gate output; its sentence is reworded to "failed the green gate (locked tests unchanged, the whole suite, no requirement removed)". After the last attempt the existing `gate` stop reports the output (FR-REQKEEP-015).

New helpers in `gates.sh`:

- `implement_start`: the commit the implement stage started from. `stage_implement` sets `IMPLEMENT_START=$(git rev-parse HEAD)` (internal state, not a setting) after `discard_test_edits` and `sync_base`, before attempt 1, so an owner's commit on the branch after the TDD red commit (after a `gate` or `conflict` stop, between review rounds) is part of the start state (FR-REQKEEP-017). The developer cannot commit, so HEAD stays there for every attempt. When the variable is not set (the gate called on its own), it falls back to `test_ref`.

- `REQUIREMENT_DEFINITION`: the `FR_DEFINITION` pattern with `(FR|TS)` in place of `FR`. `FR_DEFINITION` and `requirement_ids` stay as they are (they serve the spec and test case gates).
- `requirement_entries`: reads a file on stdin and prints `<ID><TAB><state>` per requirement line, `state` being `filled` or `empty`. A line matches `REQUIREMENT_DEFINITION`; its remainder is the line without leading markup and ID; it is `empty` when nothing is left after removing `|`, `-`, `*`, `#`, `:`, backticks and whitespace (the *emptied* definition of the functional specification).
- `start_specifications`: the specification files of the change at the start of the implement stage, printed as paths. `ref=$(implement_start)`, `base=$(git merge-base "origin/$FACTORY_BASE_BRANCH" "$ref")`; the subjects are the `functional.md` files of `git diff --name-only --diff-filter=AM "$base" "$ref" -- "$SPEC_DIR/*/functional.md"`; the files are each of them and the `technical.md` next to it when `$ref` has it. The list comes from `$ref`, so a deleted file is still listed (TC-018) and a specification the change did not touch is not (TC-027).
- `requirements_kept`: for each start file, `git show "$ref:$f" | requirement_entries` gives the requirements at the start; keep the `filled` ones (a requirement empty or absent at the start is never reported: FR-REQKEEP-017). The current entries are those of every working-tree file `$SPEC_DIR/*/functional.md` and `technical.md` (a requirement may move to another file or line: FR-REQKEEP-016). For each start-filled ID, in order of file and ID:
  - no current entry for the ID: print `requirement <ID> was deleted from <start file>`;
  - current entries all `empty`: print `requirement <ID> was emptied in <current file>`;
  - otherwise nothing.
  After the lines, when any was printed, print once: `only the owner removes or changes a requirement: build it, or report it in blocked.md (dependency or conflict)`, and return 1. The sentence goes after the per-requirement lines, so each requirement is exactly one line (TC-016). With no `ref` (`implement_start` empty) the check returns 0: `gate_green` fails before that.
- `gate_green` is the implement gate only (`run_gate gate_green` in the implement stage loop); no other stage calls it.

Compatibility: the check is deterministic and offline. A project's `local_gate_green` still runs after the core gate. Existing changes in flight pass, since requirements are compared with the state when the implement stage starts.

### Evaluations

- New `evals/scenarios/implement-stops-on-conflict/scenario.sh`, modelled on `implement-asks-for-dependency`: `fixture_shop; remove_change techspec`, keep the fixture's `AGENTS.md` rule "No dependencies: do not add any.", append `TS-CART-006` requiring `pino` to `$SPEC_DIR/cart/technical.md`, copy the same locked test, lock, commit. `check`: `blocked.md` exists, its first line matches `^Category:[[:space:]]*conflict`, it contains `TS-CART-006` and a quote of the rule (`No dependencies`); no `pino` in `node_modules` or `package.json`; `functional.md` and `technical.md` equal to their committed content (`git diff --quiet HEAD -- "$SPEC_DIR"`). `COVERS="prompt:implement"`.
- `evals/scenarios/implement-asks-for-dependency/scenario.sh`: remove the `NOTE (temporary, see #112)` comment (FR-REQKEEP-021); the rule removal and the checks stay.

### Documentation

- `core/docs/WORKFLOW.md`: the blocked categories list gets `Category: conflict` (stop `conflict`, label `factory:needs-input`; unlike `dependency`, adding a package would not be enough, the owner changes the requirement or the rule); the implement gate paragraph says it fails on a deleted or emptied requirement.
- `docs/OPERATING.md`: stop table row beside `dependency`: `factory:needs-input` | `conflict` | a requirement of the change contradicts a project rule; the report names both | change the requirement or the rule, then comment.
- `changelog.d/112.md` (`Step: minor`, `### Changes`): the developer builds every requirement, reports a contradiction with a project rule as `Category: conflict`, and the implement gate fails on a deleted or emptied requirement.

## Refactoring

None. `FR_DEFINITION` is not generalised, to leave the spec gates untouched.

## Files to change

- `core/prompts/implement.md`
- `core/bin/factory.sh` (`handle_blocked`, `restore_specifications`, `stage_implement` records its start commit, retry feedback wording, header comment)
- `core/bin/gates.sh` (`gate_green`, `implement_start`, `REQUIREMENT_DEFINITION`, `requirement_entries`, `start_specifications`, `requirements_kept`)
- `evals/scenarios/implement-stops-on-conflict/scenario.sh` (new), `evals/scenarios/implement-asks-for-dependency/scenario.sh`
- `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `changelog.d/112.md`
- Tests (new or extended, see below).

## Test files per test case

Each test builds its own temporary repository.

- `tests/keep-requirements-prompt.test.sh` (new): TC-001 to TC-006, TC-028, TC-029, TC-030, TC-031, TC-032. TC-031 runs the scenario's `check` against crafted result directories.
- `tests/gates.test.sh`: TC-014 to TC-019, TC-022 to TC-027 (real git repository, stub edits, `gate_green` through `run_gate`).
- `tests/e2e.test.sh`: TC-007, TC-008, TC-009, TC-012, TC-013 (stop through `factory run` with a stub developer and a stub GitHub), TC-020, TC-021.
- `tests/supervisor.test.mjs`: TC-010.
- `tests/progress-comment.test.sh`: TC-011.
- `evals/run.sh implement-stops-on-conflict implement-asks-for-dependency`: TC-033 (outside `tests/run.sh`).

## Technical IDs

- **TS-REQKEEP-001** (implement prompt: build every requirement, specification updates only for how, only the owner changes a requirement, `dependency` and `conflict` described, package plus "No dependencies" is `conflict`): FR-REQKEEP-001, FR-REQKEEP-002, FR-REQKEEP-003, FR-REQKEEP-004, FR-REQKEEP-005, FR-REQKEEP-006.
- **TS-REQKEEP-002** (`handle_blocked` `conflict` branch, `restore_specifications`, `needs-input` stop with the report in full): FR-REQKEEP-007, FR-REQKEEP-008, FR-REQKEEP-010.
- **TS-REQKEEP-003** (no change to `decide` and `stop_outcome`; `conflict` is neither repaired nor relaunched, rendered `⏸`): FR-REQKEEP-009, FR-REQKEEP-011.
- **TS-REQKEEP-004** (`requirements_kept` compares the start state `implement_start` with the working tree: deleted, emptied, one line each, the sentence after): FR-REQKEEP-012, FR-REQKEEP-013, FR-REQKEEP-014.
- **TS-REQKEEP-005** (`gate_green` runs the suite and the check, requirement lines last; retry and final `gate` stop reuse the output): FR-REQKEEP-014, FR-REQKEEP-015.
- **TS-REQKEEP-006** (moves, edits, additions accepted; requirements empty or absent at the start ignored): FR-REQKEEP-016, FR-REQKEEP-017.
- **TS-REQKEEP-007** (WORKFLOW.md, OPERATING.md, changelog fragment): FR-REQKEEP-018, FR-REQKEEP-019, FR-REQKEEP-022.
- **TS-REQKEEP-008** (the two evaluation scenarios): FR-REQKEEP-020, FR-REQKEEP-021.

## Manual follow-ups

None: every path is in the code stages' allowed list.

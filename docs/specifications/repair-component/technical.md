# Technical specification: repair within the issue's component (#213)

Functional specification: `functional.md`. Test cases: `docs/changes/2026-12-24-1413-issue-213-211-repair-within-the-issue-s-component/testcases.md`.

## Tiers

- Scripts (`core/bin/repair.sh`): affected. Component binding, permissions, suite, one-way handling.
- Supervisor (`core/bin/supervisor.mjs`): affected. One new supervisor marker `one-way`, one new snapshot field, one new relaunch reason text.
- Prompts and docs (`core/prompts/repair.md`, `core/docs/WORKFLOW.md`, `changelog.d/`): affected.
- Workflows, installer, skills, templates: not affected (`factory-repair.yml` still starts on the `repair` marker only; the supervisor already runs after every run and every 15 minutes, which picks up a merged pull request).
- API contract: none. Single component (the factory itself), so no `contract.md`.
- Schema or data migration: none. Nothing hard to undo; no rollback beyond reverting the change.

## Design

### Component of the repair (`repair.sh`)

`load_config` leaves a monorepo with no component bound and the defaults `src/**`, `tests/**` in `FACTORY_CODE_PATHS`. The repair binds a component itself, after `gather_context` (which fetches `origin/ai-dev/issue-N`):

- `issue_component`: reads `components` of the issue's `state.json` on `origin/ai-dev/issue-N` (same lookup as `branch.md`: `git ls-tree` under `$CHANGES_DIR`, file `issue-N-*/state.json`). Prints the name only when the list holds exactly one name that `component_root` knows. No branch, no state file, no record, several, or an undeclared name: prints nothing.
- Without `FACTORY_COMPONENTS`: nothing changes (FR-007).
- With one component: `activate_component "$name"` (existing, `lib.sh`). It sets that component's stack, test hint, code paths, commands and `project_tests`; no other component's setting is visible.
- With none: `REPAIR_CODE_PATHS=()` and `REPAIR_CODE_COMMANDS=()`. Otherwise `REPAIR_CODE_PATHS=("${FACTORY_CODE_PATHS[@]}")`, `REPAIR_CODE_COMMANDS=("${FACTORY_CODE_COMMANDS[@]}")`. `run_repair_agent` uses these two arrays instead of `FACTORY_CODE_PATHS` and `FACTORY_CODE_COMMANDS`; the shared paths (`$CTX/**`, `.factory/local/**`, `$FACTORY_DOCS/**`, API contract) stay as they are.
- Run context of the agent: bound, `- Component: <name> (root <root>)` and its stack and test hint. Unbound in a monorepo, `- Component: none is bound to this issue (it stopped before its technical specification named one). You may edit only: <the edit paths>. You have no command to run a component's tests. When the fix needs a change in component code, answer \`Result: cannot-fix\` and say in the summary that the fix is in component code, naming the files when you know them.`, followed by `components_summary` for information. The give-up comment already carries the summary (FR-005).

### Check of the fix (`check_fix`)

`run_all_tests` is replaced by `run_suites`:

- Flat, or a bound component: `run_all_tests` (the activated `project_tests`) with `errexit` off, so its result is the exit status of `project_tests` as before this change and as in the `green` gate.
- Unbound monorepo: for each name of `component_names` in order, print `==> suite: <name>`, then run `( set -e; activate_component "$c"; run_all_tests )` with `errexit` on, outside any `if`/`||` (the pattern of `setup_project`: `set +e`, the subshell, `rc=$?`, `set -e`). On the first failure print `the suite of component <name> fails (status <rc>)` and return 1. The output is trimmed by `gate_log | tail -60` as today, so the failing name stays in it.
- Bash ignores `errexit` in everything that runs inside an `if`, `||` or `&&` condition, command substitutions included, even after a later `set -e`. So neither call is a condition: `check_fix` runs `out=$(set -e; run_suites 2>&1); rc=$?` between `set +e` and `set -e`, and the attempt loop runs `why=$(check_fix); rc=$?` the same way.

Sensitive paths (`forbidden`) and the syntax check stay first, so they apply to every case (FR-011).

### One-way fixes (`repair.sh`)

After `git commit` and before `git push`, `ONEWAY=$(one_way_changes)` (`gates.sh`, existing; same rule as a factory pull request, with the test-file pattern of the bound component or the default). `one_way_changes` compares with `origin/$FACTORY_BASE_BRANCH`, so it must run on the repair branch after the commit; it needs no change.

- Empty: as today (push, pull request, merge, relaunch comment) (FR-012).
- Not empty: push, `gh pr create` with a body that has the summary, the lines `- \`<path>\` (by path)` / `(by content)` (the `(path)`/`(content)` suffixes of `one_way_changes` are rewritten) and "This pull request changes something the project reserves for a human (FACTORY_ONE_WAY_PATHS / FACTORY_ONE_WAY_PATTERN). Review it and merge it yourself; the factory does not merge it." No `gh pr merge`. Then one issue comment through `supervisor_comment` with the factory marker and the supervisor marker `{"action":"one-way","reason":"repair-one-way","progress":"<stage>/<round>","pr":<number>}`: the pull request URL, the list of one-way changes, and "Merging it resumes the factory at stage `<stage>`". Then `set_stage_label needs-human` (removes the earlier stage label). Exit 0.

The marker carries the factory marker, so the factory workflow ignores the comment; `factory-repair.yml` starts only on `"action":"repair"`.

### Relaunch after the merge (`supervisor.mjs`)

- `decide` gets a snapshot field `pulls`: `{ "<number>": "OPEN" | "CLOSED" | "MERGED" }`, only the pull request of the pending one-way comment. Absent or unknown means unreadable.
- Pending one-way repair: `lastSup.marker.action === 'one-way'` and `lastSup.at > lastRunAt` and no owner comment after it. Placed after the owner-comment branch and the give-up and running-repair checks, before the stop analysis. Because it requires the one-way comment to be the last supervisor event, a relaunch comment (from the merge, or from an owner comment) ends it: once per pull request (FR-014, 016), and a newer one-way comment for a later stop is a new pending repair.
- State `MERGED`: `relaunch('repaired', marker.progress, false, ...)`, `busy: true`. `relaunchText` gets a `repaired` case: `The supervisor repaired the cause of the stop in #<pr> and resumes the factory.` (the text of `repair.sh`'s relaunch comment; `relaunchIssue` already writes the `{"action":"relaunch","reason":"repaired",...}` marker without the factory marker). It needs the number: `relaunch` returns `why` with it.
- State `OPEN`: `none('waiting for the owner to merge PR #N', false)`, never a repair or relaunch whatever its age (FR-015).
- State `CLOSED`, unknown, or missing: `none('...waiting for the owner', false)`. An owner comment after the stop is handled by the existing owner branch.
- `main`: for the last supervisor marker of an issue, when it is `one-way`, `gh pr view <pr> --json state` (try/catch: failure leaves it out of `pulls`).

### Concurrency and errors

- Repair runs at most once at a time per issue (existing concurrency of the workflow). The supervisor is stateless: the decision is a function of the snapshot (TC-015).
- `activate_component` failure (a broken component function) ends the repair through `on_exit` as a give-up, as any script error.
- A merged pull request for a repair of another issue's number is ignored: the number comes from the marker.

### Compatibility

Flat configurations: same permissions, commands, suite and merge; the one-way check is new and applies to them too (the issue asks it for every repair). A repair comment, give-up and relaunch markers are unchanged; the new `one-way` action is unknown to older supervisors, which would ignore it as a non-launch marker.

## Files to change

- `core/bin/repair.sh`: component binding, `REPAIR_*` arrays, run context, `run_suites`, one-way branch.
- `core/bin/supervisor.mjs`: `decide` branch, `relaunchText` case `repaired`, `main` pull request lookup, header comment.
- `core/prompts/repair.md`: one line: when the run context says no component is bound, edit only the listed paths and answer `cannot-fix` naming component code.
- `core/docs/WORKFLOW.md`: section *Supervisor and repair* (FR-017).
- `changelog.d/213.md`: `Step: minor` (a new behaviour projects can use), `### Changes`, the sentence of FR-018 (format of `changelog.d/149.md`).
- `tests/repair-component.test.sh` (new), `tests/supervisor.test.mjs` (extended).

## Tests

| TC | Test file |
|---|---|
| TC-001 to TC-013 | `tests/repair-component.test.sh` (real `repair.sh`, stubs `gh` and `claude` only) |
| TC-014 to TC-019 | `tests/supervisor.test.mjs` (`decide` with snapshots) |
| TC-020 | `tests/repair-component.test.sh` (repair with stubs, then `node --input-type=module` importing `decide` from `core/bin/supervisor.mjs`) |
| TC-021, TC-022 | `tests/repair-component.test.sh` (doc checks); the fragment also passes `tests/release.test.sh` |
| TC-007 corner | `tests/placeholders.test.sh` unchanged |

## Technical IDs

| ID | Requirements | Content |
|---|---|---|
| TS-REPAIRCOMP-001 | FR-REPAIRCOMP-001, 002, 004, 007 | `issue_component`, `activate_component` or empty `REPAIR_*` arrays, flat unchanged |
| TS-REPAIRCOMP-002 | FR-REPAIRCOMP-005 | run context lines for the unbound case, prompt line, summary in the give-up comment |
| TS-REPAIRCOMP-003 | FR-REPAIRCOMP-003, 006, 011 | `run_suites` (bound: component suite; unbound: every suite in order, failing one named), `forbidden` kept first |
| TS-REPAIRCOMP-004 | FR-REPAIRCOMP-008, 009, 010, 012 | `one_way_changes` after the commit; pull request left open with its body; `one-way` comment; `needs-human`; otherwise merge and relaunch as today |
| TS-REPAIRCOMP-005 | FR-REPAIRCOMP-013, 014, 015, 016 | `decide` pending one-way branch, `pulls` snapshot field, `repaired` relaunch text |
| TS-REPAIRCOMP-006 | FR-REPAIRCOMP-017, 018 | WORKFLOW.md section and changelog fragment |

## Refactoring

None.

## Manual follow-ups

None. Every file above is in the paths the code stages may edit.

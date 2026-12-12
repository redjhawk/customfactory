# Run log groups: technical specification

Functional specification: [functional.md](functional.md). Issue #86 (part of #85).

## Tiers

- **Bash scripts (`core/bin`)**: affected. See Design.
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected, it never runs `factory run`.
- **Workflow templates (`templates/github/workflows/factory.yml`)**: not affected. The `Factory` step already runs `factory run`, and Actions sets `GITHUB_ACTIONS=true` in it.
- **Prompts, skills**: not affected.
- **Persistence, migrations, API contract, concurrency across components**: not affected (no stored data, no contract file, one component).
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `CHANGELOG.md` (see Files).

## Design

### Helpers in `core/bin/lib.sh`

State: `LOG_GROUP_OPEN` (`0` or `1`, default `0`).

- `group_name <stage> <attempt>` prints `<stage> · attempt <a> · round <r>` (separator: space, U+00B7, space). The round `r` comes from `state.json`: `round` counts finished reviews, so `r = round` for `triage` and `merge` (their review has just been counted; at least 1) and `r = round + 1` for every other stage. This gives FR-LOGGROUP-006 and, for a resumed run, the right round with no extra state (TC-004, TC-011).
- `group_open <stage> <attempt>` closes any open group, then starts the group:
  - `GITHUB_ACTIONS=true` exactly: prints `::group::<name>` on its own line to stderr (where `log` writes), sets `LOG_GROUP_OPEN=1` and records the opening process (`LOG_GROUP_PID=$BASHPID`).
  - Otherwise: prints a blank line, then `=== <name> ===` (the blank line guarantees the header is on its own line); sets nothing else, no workflow command (FR-LOGGROUP-012).
- `group_close` prints `::endgroup::` on its own line and resets `LOG_GROUP_OPEN=0`, only when a group is open and the current process opened it. Otherwise it does nothing. It is idempotent, and a `die` in a subshell (a command substitution, a reviewer in the background) never prints an unmatched `::endgroup::`.
- `die` calls `group_close` first, so the `ERROR:` line is outside the group (FR-LOGGROUP-010).

Groups never nest: `group_open` always closes first (Exclusions).

### Where groups open and close in `core/bin/factory.sh`

- **Main loop**: after the skip handling (a skipped stage never reaches this point, so no group: FR-LOGGROUP-011) and `set_stage_label`, call `group_open "$stage" 1`; after `run_hook after`, call `group_close`. So the hooks, the stage's preparation (`prepare_tests`, `sync_base`, base merge), the agent and the gate are inside attempt 1 (FR-LOGGROUP-007). `log "stopped after --until"` is after the close.
- **`run_stage`**: for `attempt >= 2` call `group_open "$name" "$attempt"` at the top of the loop (it closes the previous group). The failed-gate `log "attempt N of ... failed ..."` is the last line of its attempt, because nothing prints before the next `group_open` (FR-LOGGROUP-008). A blocked report that triggers `continue` opens the next attempt the same way. `attempt` counts against `STAGE_ATTEMPTS` (FR-LOGGROUP-004). The last attempt's failure goes to `gate_failed`, which prints the gate output (still in the group) and then calls `stop_for_user`.
- **`stage_implement`**: for `attempt >= 2` call `group_open implement "$attempt"` at the top of the loop. The count restarts at 1 each time the stage runs, since the main loop opens attempt 1 and the loop variable restarts (FR-LOGGROUP-005).
- **`stage_review`**: the second reviewer pass for a missing JSON array stays in the `review` group (no `group_open`).
- **`advance` and `goto_stage`**: unchanged. They run inside the stage, and closing there would put the `after` hook outside its group (FR-LOGGROUP-007); the main loop's `group_close` after `run_hook after` ends the group. Stages skipped from `state.json` are advanced past in the main loop between groups, and the `factory:small` line is printed before the loop, so both are outside any group (FR-LOGGROUP-009, TC-007).
- **`stop_for_user`**: call `group_close` before the comment, checkpoint and `log "stopped: ..."` (FR-LOGGROUP-010).
- **`report_failure` (EXIT trap)**: call `group_close` first, so a crash or `set -e` abort never leaves a group unclosed. The INT/TERM trap does the same before `exit 130` (TC-009).
- Unknown stage in `state.json`: `die` runs before any `group_open`, so no group (TC-010).

### Compatibility, errors, concurrency

No line the factory printed before is removed or reworded; the change adds the marker or header lines only, so `FR-LOGGROUP-009` holds by construction. Exit statuses are unchanged: the helpers return 0 and do no `exit`. The group state is process-local; parallel reviewers write into the same open group. The `repair`, `supervisor`, `tickets` and `update` commands never call `group_open`, so their output is unchanged (Exclusions), apart from `die` calling the no-op `group_close`.

Newline handling: agent and gate output ends with a newline; `::endgroup::` and `::group::` are printed without a leading blank line, so the gate failure line stays the last line in its group. Only the local header has a leading blank line.

## Refactoring

None.

## Files to change

- `core/bin/lib.sh`: `LOG_GROUP_OPEN`, `group_name`, `group_open`, `group_close`; `die` calls `group_close`.
- `core/bin/factory.sh`: calls as listed above in the main loop, `run_stage`, `stage_implement`, `stop_for_user`, `report_failure`, the INT/TERM trap.
- `core/docs/WORKFLOW.md`: a section on the run log: one group per stage attempt, the name format `<stage> · attempt <a> · round <r>`, what is outside groups, local `=== ... ===` headers.
- `docs/OPERATING.md`: how to find a stage in the run's `Factory` step.
- `CHANGELOG.md`: entry in the unreleased (newest) section.
- `tests/log-groups.test.sh` (new): the tests below, using the stub `gh` and `claude` of `tests/e2e.test.sh` (copy its harness; a shared helper file is not a test file and is not locked).

## Test files per test case

| TC | File |
|---|---|
| TC-001, TC-002, TC-003, TC-004, TC-006, TC-007, TC-008, TC-009, TC-010, TC-011 | `tests/log-groups.test.sh` (e2e) |
| TC-005 | `tests/log-groups.test.sh` (integration: real scripts and git repository, stub agent, hook printing `HOOK-MARKER`) |
| TC-012 | `tests/log-groups.test.sh` (static check on `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `CHANGELOG.md`; in the style of `tests/static.test.sh`) |

## Technical IDs

- **TS-LOGGROUP-001** (`group_name`, round from `state.json`): FR-LOGGROUP-002, FR-LOGGROUP-006.
- **TS-LOGGROUP-002** (`group_open`/`group_close`, GitHub Actions markers, no nesting): FR-LOGGROUP-001, FR-LOGGROUP-003.
- **TS-LOGGROUP-003** (main loop opens attempt 1, `run_stage` and `stage_implement` open attempts >= 2): FR-LOGGROUP-004, FR-LOGGROUP-005, FR-LOGGROUP-007, FR-LOGGROUP-008.
- **TS-LOGGROUP-004** (close in `advance`, `goto_stage`, `stop_for_user`, `die`, EXIT and signal traps; skipped stages never open): FR-LOGGROUP-009, FR-LOGGROUP-010, FR-LOGGROUP-011.
- **TS-LOGGROUP-005** (local header, no workflow command): FR-LOGGROUP-012.
- **TS-LOGGROUP-006** (documentation and changelog): FR-LOGGROUP-013.

## Manual follow-ups

None: the workflow template needs no change.

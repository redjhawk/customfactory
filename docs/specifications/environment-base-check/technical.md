# Environment base check: technical specification

Functional specification: [functional.md](functional.md). Issue #214 (part of #211). Test cases: `docs/changes/2026-12-25-0018-issue-214-211-treat-an-environment-stop-as-a-base/testcases.md`.

## Tiers

- **Bash scripts (`core/bin/factory.sh`)**: affected. `handle_blocked` runs the base check for `environment`; `base_suite` picks the suite by component and tells "cannot run" from "fails". See Design.
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected. It resumes any issue with `waiting_on` when that issue is closed, whatever the report (FR-ENVBASE-010); the base-bug queue priority is unchanged.
- **Prompts**: `core/prompts/implement.md` names the categories; one sentence says an `environment` report is also checked on the base branch (no new rule for the agent). Other stage prompts unchanged.
- **Documentation**: `core/docs/WORKFLOW.md` (categories paragraph), the comment above `handle_blocked`, a `changelog.d/` fragment.
- **Persistence, migrations, API contract, components, hard-to-undo changes**: not affected. No state field is added: the stop is the existing `waiting` stop with `waiting_on`. One component (the factory), no contract file.

## Design

### `handle_blocked` (`core/bin/factory.sh`)

The download rewrite and the `dependency`, `contract`, `feature-path` and `issue` branches stay first and unchanged, so an environment report about a download is already `dependency` by the time the base check is reached (FR-ENVBASE-008).

The `base-branch` branch stays as it is; a new `environment` branch follows it (`^Category:[[:space:]]*environment`, case-insensitive), so the two verdict tables stay apart:

| `base_suite` status | `base-branch` | `environment` |
|---|---|---|
| 0 (passes) | unchanged: `BLOCKED_FEEDBACK`, return 0 | log, fall through to the `blocked-env` stop (FR-ENVBASE-005) |
| 1 (fails) | `wait_for_base_fix` | `wait_for_base_fix` (FR-ENVBASE-002, 003) |
| 2 (cannot run) | unchanged: `die "could not prepare a worktree ..."` | log `the base check could not run: <tail>`, fall through to the `blocked-env` stop (FR-ENVBASE-006) |

Before calling `base_suite` for an environment report the run logs `<stage> stage: checking <base> for an environment report` (the Loading state, FR-ENVBASE-001). `wait_for_base_fix` is reused as is: it reuses the open base bug (lowest number), else opens an AI request with `priority:must` and the bug; the stop is `stop_for_user waiting base-bug ... {"waiting_on": N}`. Its text says "The developer reports tests that fail outside this change", which fits both categories and stays untouched (TC-017). A failure to create the bug dies as today, never falls back to `blocked-env` (TC-021). The stop is not `blocked-env` and writes no repair marker; repair attempts are counted only by `repair.sh` on `blocked-env` stops, so none is counted (FR-ENVBASE-003). A rerun finds the open bug again (TC-022).

The comment above `handle_blocked` is updated: `base-branch` and `environment` both run the base check; anything else, or an environment report that passes or cannot be checked, is a `blocked-env` stop.

### `base_suite` (suite by component, FR-ENVBASE-007)

Today `base_suite` runs `run_all_tests` = `project_tests` of the process. With components declared and the change not yet bound, `project_tests` is unset and the call would fail like a red suite, which would open a false base bug. New behaviour:

- No components declared: `project_setup`, then `run_all_tests` in the worktree (as today).
- Components declared and `COMPONENT` set (the change is bound; the process already holds that component's `project_*`): the same, so only that component's setup and suite run.
- Components declared, `COMPONENT` empty: in the worktree, for each component in declaration order, a subshell runs `activate_component <c>`, then `suite_in_worktree` (`project_setup`, `run_all_tests`; 2 when the setup fails, 1 when the suite fails, so a suite exiting 2 is never read as "cannot run"). The status is 2 when a setup fails, else 1 when any suite fails, else 0. A suite failure does not stop the loop (the output shows every red component).

Status contract is unchanged: 0 passes, 1 fails, 2 the worktree or setup failed. `git worktree add` failing still returns 2 (TC-007). The suite output goes through `gate_log` and `tail -30` as today. Credentials stay unset by `run_all_tests`.

### Concurrency and errors

The worktree is a fresh `mktemp -d`, removed on every path. One open base bug at a time is kept by `wait_for_base_fix` (read of open `base-bug` issues). Two runs that race can still open two bugs, as today; not changed.

## Files to change

- `core/bin/factory.sh`: `handle_blocked` (condition, three-way verdict, log lines, comment), `base_suite` (component loop).
- `core/prompts/implement.md`: one sentence on `Category: environment` (checked on the base branch).
- `core/docs/WORKFLOW.md`: categories paragraph (FR-ENVBASE-011): `environment` also runs the base check; fails there, waits for a base bug; passes, `blocked-env` for the supervisor's repair; `base-branch` entry kept.
- `changelog.d/<name>.md`: the sentence of FR-ENVBASE-012, in the format of the other fragments.
- New tests: `tests/environment-base-check.test.sh` (below).

## Tests

All in `tests/environment-base-check.test.sh`, in the style of `tests/ai-requests.test.sh` (real `handle_blocked`, `base_suite`, `wait_for_base_fix` against a local git `origin` and the fake GitHub), except where stated.

| TC | File |
|---|---|
| TC-001 to TC-022, TC-026, TC-027 | `tests/environment-base-check.test.sh` |
| TC-019, TC-020 (supervisor pass) | `tests/environment-base-check.test.sh`, driving the supervisor's resume as the existing waiting-issue tests do (`tests/*.test.sh` or `.mjs` that already cover `waiting_on`; reuse their harness) |
| TC-023 (WORKFLOW.md and comment wording) | `tests/environment-base-check.test.sh` |
| TC-024 (changelog fragment) | `tests/environment-base-check.test.sh`; the format is also covered by the existing changelog test |
| TC-025 (full run) | `tests/environment-base-check.test.sh`, using the full-run harness of the existing end-to-end factory tests |

## Technical requirements

- **TS-ENVBASE-001** (FR-ENVBASE-001, 005, 006, 009): `handle_blocked` runs `base_suite` for `base-branch` and `environment`; the three-way table above decides; other categories never call it.
- **TS-ENVBASE-002** (FR-ENVBASE-002, 003, 004, 010): a failing check calls the unchanged `wait_for_base_fix`; the stop is `waiting` with `waiting_on`, with no repair marker and no repair counter; the supervisor resumes it on close.
- **TS-ENVBASE-003** (FR-ENVBASE-007): `base_suite` runs the bound component's suite, or every component's suite when none is bound, or the whole suite without components.
- **TS-ENVBASE-004** (FR-ENVBASE-008): the existing download rewrite precedes the base check; no change to it.
- **TS-ENVBASE-005** (FR-ENVBASE-011, 012): documentation and changelog fragment.

## Refactoring

None.

## Manual follow-ups

None: every file is inside the paths the code stages may edit.

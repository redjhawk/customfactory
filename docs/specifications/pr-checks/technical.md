# Pull request checks that could not run: technical specification

Functional specification: [functional.md](functional.md). Issue #79.

## Tiers

- **Bash scripts (`core/bin`)**: affected. `core/bin/factory.sh` (`pr_checks`, `checks_gate`, `stop_for_user`) and `core/bin/lib.sh` (a classifier). See Design.
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected. It already relaunches a run stopped with the `usage-limit` marker after `resets_at`, at the stored stage; the checks stop writes the same marker.
- **Prompts, skills, templates, evals**: not affected.
- **Persistence**: the run's `state.json` gets three keys (below). Old state files lack them and read as empty: no migration, nothing at risk.
- **API contract**: none. Single component, no cross-component contract.
- **Documentation**: `core/docs/WORKFLOW.md` (stage 11 row and the usage-limit section) and `CHANGELOG.md`.

## Design

### Reading the checks

`pr_checks <pr>` keeps waiting for pending checks, the grace period and the timeout (FR-CHECKS-014). It now asks `gh pr checks --json name,bucket,state,link` and, once nothing is pending, no longer prints a flat list of failures. It prints one TSV record per unsuccessful check (bucket `fail` or `cancel`): `kind<TAB>name<TAB>logfile<TAB>link` (the link last, since it may be empty; the log file is `-` when none was fetched). The log of each failed check is fetched once (`gh api repos/$REPO/actions/jobs/<job>/logs`, timestamps and group lines stripped, `gate_log`) into a file under `$LOG_DIR/checks/` (`check_record`). A skipped check whose state shows a cancellation counts as `cancel`.

### Classifier (`lib.sh`)

`classify_check <bucket> <logfile|-> <fetch-status>` prints one kind:

| Kind | Rule |
|---|---|
| `passed` | bucket `pass` (or skipped without cancellation) |
| `cancelled` | bucket `cancel` |
| `usage-limited` | bucket `fail` and a log line matches `limit_pattern` (checked first, so a log with both a limit message and a test failure is usage-limited) |
| `unreadable` | bucket `fail`, not usage-limited, and: no job link, or the fetch failed, or no non-blank line |
| `real` | any other failed check |

### Decision (`checks_gate`)

After `pr_checks` returns the classified records (status 0 none or all passed, 2 still running as before), `checks_gate` decides in the order of the functional spec:

1. `real` present: write `blocking.md` with only the real failures (name, link, last 40 log lines), count `checks_returns` as before, `goto_stage implement` (FR-CHECKS-010, -011). The existing exhausted-returns stop is unchanged and only real failures reach it (FR-CHECKS-012).
2. `usage-limited` present: `stop_for_user waiting-limit usage-limit <comment> <extra>`. The comment names each check with its link; the extra is `{resets_at}` from `limit_resets_at` (the same parser as agents) of the first matching line that states a reset time (`check_resets_at` in `lib.sh`), or `{}` when none does (FR-CHECKS-004, -005). Before stopping it sets `checks_rerun=1` in the state so the relaunch re-runs the checks. `stop_for_user` gets a `usage-limit` case for its closing sentence ("The supervisor relaunches it after the reset; it resumes at this stage."). Stop counter: state keys `checks_limit_head` and `checks_limit_stops`. The head is `code_head`: the last commit that changes something outside the change folder. Every stop commits the run state, which moves the pull request's head, so the factory's own commits must not restart the count; a push of code does. When `checks_limit_head` differs from the current head, the count restarts at 0. If the count is already 3, stop with `stop_for_user needs-input checks` naming the checks and links instead, and reset the count so that the owner's answer starts a new series (FR-CHECKS-007); otherwise increment and stop as above. Any other decision of the gate (real failure, all passed, unreadable log, cancelled) resets `checks_limit_stops` to 0, so only consecutive stops count.
3. `unreadable` present: `stop_for_user needs-input checks`; per check: name, "its log could not be read", the link or "it has no link", and `run_link` when non-empty (no empty placeholder) (FR-CHECKS-008, -009). No `blocking.md` is written.
4. `cancelled` only: re-run them with `gh run rerun <run id> --failed` (`rerun_checks`; run id from the link `/runs/<id>`; re-run once per run id, passed checks are not touched), wait `FACTORY_CHECKS_POLL` seconds for GitHub to show the new attempt, and wait again with `pr_checks`. A local flag of the gate marks that this run already re-ran; a second cancellation, in the same run, stops with `stop_for_user needs-input checks` naming the checks and links (FR-CHECKS-002, -003). A refused re-run (non-zero status of `gh run rerun`) stops with `needs-input` naming the check, its link and the `gh` error text (FR-CHECKS-013). A check whose link has no `/runs/<id>` (an external status, or no link) stops the same way, naming the check, its link or "it has no link", and the reason "no workflow run to re-run" (FR-CHECKS-013); only a run id already re-run in this pass is skipped.

None of the cases 2 to 4 touches `checks_returns` (FR-CHECKS-012) nor returns 1 to the stage machine.

### Resume after the limit

At the start of `checks_gate`, when `checks_rerun=1`, the gate clears it, reads the checks once (`pr_checks`), re-runs every failed and cancelled check of the head commit (`gh run rerun <id> --failed`, once per run id), waits with `pr_checks`, then decides as above (FR-CHECKS-006). This re-run counts as the run's one re-run of cancelled checks. The state stage stays `merge` through the stop (`stop_for_user` checkpoints the state), so the supervisor's relaunch resumes there and the label `factory:waiting-limit` is removed by the next `set_stage_label` (FR-CHECKS-006, TC-013). A refused re-run here stops with `needs-input` as in case 4 (FR-CHECKS-013, TC-027). The re-run flag of cancelled checks lives only in the run, so a run started by the owner's answer reads the checks afresh (TC-024).

### Errors, concurrency, compatibility

- Log fetch failure never aborts the run: it yields `unreadable`.
- Only one run touches a change at a time (existing lock); no new concurrency.
- With `FACTORY_CHECKS=0` the gate is skipped as before. Projects without CI behave as before (TC-029).
- The specification-and-contract PR check in `factory.sh` (`pr_checks` call near line 335) keeps its stop on any failure: it only needs status 0/1/2, so `pr_checks` keeps that status contract (1 when anything is unsuccessful) and adds the records on stdout; the caller there prints them as before through a small formatting function shared with the real-failure block.

## Refactoring

The failed-check printing loop of `pr_checks` is split into the classification (`lib.sh`) and a `format_checks` helper. Reason: the three new outcomes need the kind before any text is produced. Scope: `pr_checks`, `checks_gate`, the one other caller. Risk: low, covered by TC-001, TC-028 to TC-031 on the unchanged flows.

## Files to change

- `core/bin/lib.sh`: `classify_check`, `check_resets_at`.
- `core/bin/factory.sh`: `pr_checks`, `checks_gate`, `stop_for_user` (`usage-limit` case), the specification-PR caller, a helper to re-run checks.
- `core/docs/WORKFLOW.md`: stage 11 row and usage-limit section.
- `CHANGELOG.md`: entry under the next release.
- `tests/checks.test.sh` (new): TC-001 to TC-011, TC-014 to TC-023, TC-025 to TC-030, TC-032 (integration, `gh` stub with state, link, job log, re-run refusal).
- `tests/classify-check.test.sh` (new): TC-033 (unit).
- `tests/e2e.test.sh`: extend the `gh` stub (checks with state, link and log, `run rerun` recording and refusal) and add TC-012, TC-013, TC-024, TC-031 (e2e).

Manual follow-ups: none. The `gh` token of the workflow needs `actions: write` for `gh run rerun`; without it the re-run is refused and the run stops with `needs-input` (FR-CHECKS-013), so the tests do not depend on it. Record this in the CHANGELOG entry.

## Technical IDs

- **TS-CHECKS-001** (FR-CHECKS-001, -004, -008): the classifier, kinds and precedence of the limit pattern. TC-033.
- **TS-CHECKS-002** (FR-CHECKS-010, -011, -012): the real-failure branch with only real failures in `blocking.md`; counter untouched by other kinds. TC-001, TC-002, TC-006, TC-025, TC-031, TC-032.
- **TS-CHECKS-003** (FR-CHECKS-004, -005, -007): the usage-limit stop with marker, `resets_at`, comment, and the per-head consecutive counter. TC-007 to TC-011, TC-014 to TC-016.
- **TS-CHECKS-004** (FR-CHECKS-006): the `checks_rerun` resume at the merge stage. TC-012, TC-013.
- **TS-CHECKS-005** (FR-CHECKS-008, -009): the unreadable-log stop and its comment. TC-017 to TC-024.
- **TS-CHECKS-006** (FR-CHECKS-001, -002, -003, -013): the cancelled re-run, its single retry, and the refused re-run. TC-003 to TC-006, TC-026, TC-027.
- **TS-CHECKS-007** (FR-CHECKS-014): unchanged paths for passed, none and pending checks. TC-028 to TC-030.

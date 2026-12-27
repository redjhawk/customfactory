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

## Log fetch retries and the fetch error (issue #180)

Functional rules: FR-CHECKS-015 to -022. Tiers: bash scripts affected (`core/bin/lib.sh`, `core/bin/factory.sh`); supervisor, prompts, skills, templates, evals, persistence (no new state key; the error is a file under `$LOG_DIR/checks/`), API contract: not affected. Documentation: `docs/OPERATING.md`, `core/docs/WORKFLOW.md`, `CHANGELOG.md`.

### Retry helper (`lib.sh`)

`retry_attempts <fn> [args...]` calls `fn args...` up to `FACTORY_LOG_ATTEMPTS` times (default 4), setting the global `RETRY_ATTEMPT` (1, 2, …) before each call. It stops at the first call that returns 0 and returns 0. After a failed call that is not the last it runs `sleep <pause>`; the pause starts at `FACTORY_LOG_PAUSE` seconds (default 10) and doubles after each use (10, 20, 40: 70 s in all, far under the five-minute bound of FR-CHECKS-016). After the last failed call it returns 1 without pausing. The pauses call the `sleep` command, so tests put a stub first on `PATH` (the `FACTORY_CHECKS_POLL` pattern). The bound is per check: each check starts with the first pause. The helper has no knowledge of `gh`.

### Fetch of one check (`factory.sh`, `check_record`)

For a failed check with a job link, `check_record` calls `retry_attempts fetch_check_log <name> <job> <file>`. `fetch_check_log` runs `gh api repos/$REPO/actions/jobs/<job>/logs`, stdout to `<file>.raw`, stderr to `<file>.err`. Per attempt:

- `gh` exits non-zero: the error is the stderr (the stdout when stderr is empty), the attempt fails.
- `gh` exits 0: the log is cleaned as today into `<file>`; with no non-blank line the error is `the log was empty` and the attempt fails.
- The error text is collapsed to one line (`tr` newlines to spaces, runs of blanks squeezed, trimmed) and written to `<file>.err`, replacing the earlier one; on success `<file>.err` is removed.
- Each failed attempt (including the last) calls `log "log of check <name>: attempt <n> failed: <error>"` (FR-CHECKS-021).

The record format does not change. `classify_check` is unchanged: it receives fetch status 1 after the last failed attempt (an empty log leaves a blank-only file, which it already classifies `unreadable`), so a check is `unreadable` only when the last attempt failed (FR-CHECKS-018). A successful later attempt gives the same file as a first success: the classification, blocking findings and comments contain no trace of the failed attempts (FR-CHECKS-017). A check without a job link is not fetched and not retried (FR-CHECKS-020).

### Stop comment (`checks_unreadable_stop`)

For an `unreadable` record with a link, the line becomes ``- `name`: its log could not be read (<error>). Check: <link>`` where `<error>` is the content of `${file%.log}.err`, or `the log was empty` when that file is missing or blank. The no-link line is unchanged (FR-CHECKS-019, -020). Nothing else in the gate changes: no `blocking.md`, no `checks_returns` change (FR-CHECKS-008, -009).

### Errors, compatibility

A failed fetch still never aborts the run. With `FACTORY_LOG_ATTEMPTS=1` the behaviour is that of before, plus the error in the comment. The worst wait is per failed check 70 s plus the time of each `gh` call.

### Files to change (issue #180)

- `core/bin/lib.sh`: `retry_attempts`.
- `core/bin/factory.sh`: `check_record`, new `fetch_check_log`, `checks_unreadable_stop`.
- `docs/OPERATING.md`: section "A check the factory could not read" (FR-CHECKS-022).
- `core/docs/WORKFLOW.md`: merge stage row.
- `docs/specifications/pr-checks/functional.md` already carries FR-CHECKS-015 to -022.
- `changelog.d/<fragment>.md`: a Changes entry (the release builds `CHANGELOG.md` from the fragments, `docs/RELEASING.md`).
- `tests/checks.test.sh` (extend; the `gh` stub gets per-job scripted answers per attempt, a call count in `$GHLOG`, and a `sleep` stub recording to `$SLEEPLOG`): TC-001 to TC-005, TC-007, TC-010 to TC-024.
- `tests/retry-attempts.test.sh` (new, unit): TC-006, TC-008, TC-009.
- `tests/e2e.test.sh`: TC-025 (the `gh` stub gets the same scripted job-log answers).
- `tests/docs-retry.test.sh` (new, doc): TC-026, TC-027.

Manual follow-ups: none. The pause settings are tunable by environment variables only; no workflow change is needed.

### Technical IDs (issue #180)

- **TS-CHECKS-008** (FR-CHECKS-015, -016, -018): `retry_attempts` and its bounds; unreadable only after the last attempt. TC-001 to TC-003, TC-005 to TC-010, TC-015, TC-022.
- **TS-CHECKS-009** (FR-CHECKS-017): a later success is indistinguishable from a first one. TC-001, TC-002, TC-004, TC-023, TC-025.
- **TS-CHECKS-010** (FR-CHECKS-019, -020): the `.err` file and the stop comment line, with the empty-log and no-link cases. TC-011 to TC-014, TC-016 to TC-018, TC-024.
- **TS-CHECKS-011** (FR-CHECKS-021): one run-log line per failed attempt. TC-002, TC-019 to TC-021, TC-025.
- **TS-CHECKS-012** (FR-CHECKS-022): documentation. TC-026, TC-027.

## Validated and bounded log retry settings (issue #242)

Functional rules: FR-CHECKS-023 to -028 (use cases UC-CHECKS-008 to -010; owner decisions on the issue: 1 and 2 attempts stay allowed, 0 and negatives fall back to 4, the last pause is shortened to the budget left and no attempt follows it). This amends "Retry helper" of issue #180.

Tiers: bash scripts affected (`core/bin/lib.sh`, `retry_attempts` only; `factory.sh` calls it unchanged). Supervisor, prompts, skills, templates, evals, persistence, API contract: not affected. Documentation: `core/docs/WORKFLOW.md` merge stage row and a changelog fragment. No migration, no data at risk; rollback is reverting the commit.

### Design (`retry_attempts`)

1. Validation, in the helper, before the loop:
   - `attempts`: `FACTORY_LOG_ATTEMPTS` when it matches `^[1-9][0-9]*$`, else 4 (unset, empty, `0`, negative, decimal, `+3`, trailing text and leading space all fail the match, FR-CHECKS-024).
   - `pause`: `FACTORY_LOG_PAUSE` when it matches `^[0-9]+$`, else 10 (FR-CHECKS-023). `0` is valid.
   - Numbers are read in base 10 (`10#$v`, so `007` is not octal). A value of more than 9 digits is clamped to 999999999 so the arithmetic cannot overflow; the budget below makes the size irrelevant.
   - The validation is silent (no log line), and a failed check with a job link always gets at least one attempt because the attempts are at least 1.
2. Budget: constant 300 s of pauses per call of `retry_attempts` (so per check, FR-CHECKS-025); `spent=0`.
3. Loop, per attempt `n`: set `RETRY_ATTEMPT=n`, run `"$@"`, return 0 on success. After a failure: break (return 1) when `n` is the last attempt or `spent >= 300`. Otherwise pause `min(pause, 300 - spent)`, add it to `spent`, then `pause = min(pause * 2, 300)` and make the next attempt.
   - A pause of 0 is run as `sleep 0` (recorded, valid) and never changes `spent`, so the attempts all run.
   - The pause that reaches the budget is made, the attempt after it is made, then the loop stops: no pause of 0 is added for the budget and no further attempt (TC-109, TC-111, TC-112).
   - Worked results (default 4 attempts): PAUSE 60 gives pauses `60 120 120`; PAUSE 1000 gives `300` and 2 calls; PAUSE 10 with 50 attempts gives `10 20 40 80 150` and 6 calls; PAUSE 7 with 100 attempts gives `7 14 28 56 112 83` and 7 calls. The defaults are untouched: `10 20 40`.
4. `ATTEMPTS=1`: no pause, one call. `ATTEMPTS=2`: one pause. FR-CHECKS-015 (at least 3 attempts, increasing pauses) now holds for the default settings only (FR-CHECKS-028).
5. Concurrency, errors: none new; the helper stays free of `gh` and of state. The worst wait per failed check is 300 s of pauses plus the `gh` call times.

### Files to change (issue #242)

- `core/bin/lib.sh`: `retry_attempts` (and its comment).
- `core/docs/WORKFLOW.md`: merge stage row (FR-CHECKS-026).
- `changelog.d/242.md` (new fragment; `changelog.d/180.md` keeps its text) carries the upgrade note (FR-CHECKS-026): invalid values (including `0` and negatives for attempts) fall back to the default, 1 or 2 attempts are allowed, the pauses for one check never pass five minutes (last pause shortened, no attempt after it). It uses the `Step:` and `### Upgrade notes` form of `changelog.d/180.md`.
- Tests (all in the allowed `tests/` paths):
  - `tests/retry-attempts.test.sh` (extend, unit): TC-101 to TC-104, TC-108 to TC-115, TC-120, TC-121, TC-128.
  - `tests/checks.test.sh` (extend, integration; the `gh` stub and the `sleep` stub already exist): TC-105 to TC-107, TC-116 to TC-119, TC-122 to TC-126.
  - `tests/e2e.test.sh` (extend): TC-127.
  - `tests/docs-retry.test.sh` (extend, doc): TC-129, TC-130.
- `docs/OPERATING.md`: unchanged (FR-CHECKS-026 names only the changelog fragment and the WORKFLOW row).

Refactoring: none. Manual follow-ups: none.

### Technical IDs (issue #242)

- **TS-CHECKS-013** (FR-CHECKS-023, -024): validation of both settings with fall back to the default; at least one attempt. TC-101 to TC-107, TC-127.
- **TS-CHECKS-014** (FR-CHECKS-016, -025, -027): the 300 s budget per check, shortened last pause, no attempt after it. TC-108 to TC-119.
- **TS-CHECKS-015** (FR-CHECKS-015, -028): 1 and 2 attempts allowed; FR-CHECKS-015 for the default. TC-120 to TC-126, TC-128.
- **TS-CHECKS-016** (FR-CHECKS-026): changelog fragment and WORKFLOW row. TC-129, TC-130.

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

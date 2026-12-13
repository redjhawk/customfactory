# Run summary table and stage durations: technical specification

Functional specification: [functional.md](functional.md). Issue #88 (part of #85). Builds on the stage groups of #86 (`docs/specifications/run-log-groups/technical.md`) and the progress comment of #87 (`docs/specifications/progress-comment/technical.md`), both on the base branch.

## Tiers

- **Bash scripts (`core/bin`)**: affected. See Design.
- **Supervisor (`core/bin/supervisor.mjs`)**: not affected. It does not read the job summary, and the progress comment keeps its factory marker and form.
- **Workflow templates**: not affected. `GITHUB_STEP_SUMMARY` is set by GitHub Actions for every step; no permission is needed to write it.
- **Prompts, skills**: not affected.
- **Persistence**: the progress comment's JSON gains two optional keys per stage (`secs`, `t0`), see Data. No `state.json` key, no migration: a comment without the keys (written before this change) is read as "duration unknown" and nothing breaks; deleting the comment loses only the durations. The run's own attempt list is a temporary file of the run, never committed.
- **API contract**: none.
- **Documentation**: `core/docs/WORKFLOW.md`, `docs/OPERATING.md`, `CHANGELOG.md`.

## Design

### Data: durations in the progress comment

Each stage of the progress JSON (`progress-comment/technical.md`, Data) gets:

- `secs`: the total seconds of its finished attempts in its section: a number, or `null` when any attempt's duration is unknown. `blank` stages start at `0`; a stage read without the key (an older comment) is `null`.
- `t0`: the epoch second at which the attempt now running started (number), else `null`/absent.

jq definitions (added to `PROGRESS_JQ`; `now` is a new named argument of `progress_update`, the epoch seconds from `runsum_now`, or `""` when unreadable, read as `clock`: `($ARGS.named.now // "") | (tonumber? // null)`, so that `progress_render` and `format_duration`, which pass no such argument, still compile the definitions):

- `closet`: for a stage with state `running`, `secs = (if .secs != null and .t0 is a number and clock is a number then .secs + max(0; clock - .t0) else null end) | .t0 = null`. Used by every definition that leaves `running`: `settle`, `stop`, `stage_end`, and `running` for the stage that runs again (a retry adds its previous attempt first). For `stage_end`, `clock` is the end of the gate (below).
- `running($n; $a; $r)`: sets `.t0 = clock` on the new running stage, keeps `secs` (a stage stopped in one run and resumed adds both runs: FR-RUNSUMMARY-010); a `null` `secs` stays `null` (FR-RUNSUMMARY-011). A stage still `pending` has not run in its section: its `secs` starts at `0`, so a pending stage of an older comment (no key) gets a duration once it runs.
- `reconcile`: a stage left `running` by a run that died gets `secs = null` before it is settled (its end is unknown).
- `dur`: seconds to the duration format: `<60` → `<s>s`; `<3600` → `<floor(s/60)>m`; else `<h>h <mm>m` (minutes on two digits).
- `mdline`: for states `passed`, `failed`, `stopped` and a number `secs`, ` (<dur>)` is appended to the name part right after `L`, before the failure reason: `✅ L (4m)`, `❌ L (12m) gate failed`, `⏸ L (3m)`. Running, pending, skipped lines, and a `null` `secs`, show none. The comment shows the same in Actions and locally (the JSON is the same).

`stage_end` takes the end of the gate: the main loop sets `RUNSUM_AT=$(runsum_now)` right after `"stage_$stage"` returns (before `run_hook after`), and `runsum_now` returns `$RUNSUM_AT` when set; the main loop clears it after `progress_stage_end`. So hooks are not counted (FR-RUNSUMMARY-004).

`format_duration <seconds>` (bash, `lib.sh`): prints the duration format, by running the same jq `dur` (`jq -nr --argjson s "$1" "$PROGRESS_JQ"' $s | dur'`); unit-tested directly (TC-008), so there is one implementation.

### New file `core/bin/runsummary.sh`

Sourced by `factory.sh` right after `progress.sh`. Its functions never `exit`, never fail the run (`set +e` in a subshell where needed, always return 0), and do nothing in a run that is not in GitHub Actions except keep no file (FR-RUNSUMMARY-008).

- `runsum_now`: the clock. Prints `$RUNSUM_AT` when set; else the content of the file named by `FACTORY_CLOCK` when set (a test seam: tests and stub agents advance the file's epoch; never set in production); else `date +%s`. A value that is not an integer counts as unknown.
- The run's attempt list: a TSV file `$LOG_DIR/run-summary.tsv`, truncated at `runsum_begin`'s first call of the run (`RUNSUM_STARTED`; a file left in the same `LOG_DIR` by an earlier run is never read). Columns: `stage`, `attempt`, `round`, `start`, `end`, `result`; a time the clock could not give is `-` (`runsum_time`), since bash `read` merges empty tab-separated fields. A row with an empty `end` is the open attempt (at most one).
- `runsum_begin <stage> <attempt>`: called by `group_open` (lib.sh, `declare -F` guarded, before `progress_running`, with the group's numbers from `group_name`'s own `stage_round`). It first closes an open row with `❌ gate failed` (a new attempt of the same stage means the previous gate failed; the main loop closes its rows itself with `✅`), then appends the row with `start=$(runsum_now)`. Only when `GITHUB_ACTIONS=true`.
- `runsum_end <result> [end]`: closes the open row (if any) with `end` (default `runsum_now`) and the result text, which is one of `✅`, `❌ gate failed`, `❌ blocked`, `❌ usage limit`, `❌ error`, `⏸`.
- `runsum_stop <state> <text>`: called by `progress_stop` after it computed its reason mapping (the single mapping of FR-PROGRESS-009: `failed` + text, or `stopped`), so the table and the comment agree (TC-006): `runsum_end "❌ <text>"` or `runsum_end ⏸`. `progress_stop` calls it before `progress_apply`, so the row is closed even when `FACTORY_PUSH` is not 1 or the comment cannot be written.
- `runsum_write`: called once at the end of the run (below). When `GITHUB_ACTIONS` is not `true`, returns at once (no file is created or touched even when `GITHUB_STEP_SUMMARY` is set: TC-014). When `GITHUB_STEP_SUMMARY` is unset or empty, returns silently (TC-016). Any row still open is closed as `❌ error`. Builds the whole text first (`runsum_text`), then appends it in one write: `( printf '%s' "$text" >>"$GITHUB_STEP_SUMMARY" ) 2>/dev/null || log "run summary: could not write it to the job summary"`, one line however many rows (TC-015); the subshell keeps bash's own redirection error out of the log. Text:

  ```
  ## Stages of #<issue>

  | Stage | Attempt | Round | Result | Duration | Log |
  |---|---|---|---|---|---|
  | tests | 1 | 1 | ✅ | 4m | [log](<url>) |
  ```

  An empty list writes the heading and `No stage ran in this run.` and no table (FR-RUNSUMMARY-007). Duration is `format_duration (end - start)`, or `—` when `start` or `end` is not an integer (FR-RUNSUMMARY-011). `<url>` is `$(progress_run_url)#<slug>` where `<slug>` is the group name with each run of characters outside `[a-z0-9]` turned into `-` (`tests-attempt-1-round-1`). GitHub has no URL for a log group: the link opens this run's page, where the `Factory` step holds the group, and the fragment gives each attempt its own target (FR-RUNSUMMARY-005). The stage, attempt and round cells are those of `group_name`, so the rows equal the groups one for one (FR-RUNSUMMARY-002, TC-003); `review` with two reviewers is one group and one row, measured from its group's start to the end of its gate (TC-009). The heading's `#<issue>` is `$ISSUE`.
- A stage without an agent (`pr`, `merge`) runs under the main loop's `group_open` like any stage, so its row starts at the stage's start and ends when `stage_pr` / `stage_merge` returns (TC-007).

### Changes in existing code

- `lib.sh`: `group_open` calls `runsum_begin "$1" "$2"` (guarded like `progress_running`) before `progress_running`; `format_duration`.
- `progress.sh`: the jq definitions above; `progress_update` passes `--arg now "$(runsum_now)"`; `progress_stop` calls `runsum_stop "$state" "$text"` before `progress_apply`; `progress_settle` unchanged (it closes through `settle`).
- `factory.sh`:
  - source `runsummary.sh` after `progress.sh`.
  - main loop: after `"stage_$stage"`: `RUNSUM_AT=$(runsum_now)`, then `run_hook after`, `progress_stage_end`, `runsum_end ✅` (its end is still `RUNSUM_AT`, the gate's end), `RUNSUM_AT=""`. The row closes only after the after hook and the comment: when either fails under `set -e`, the row is still open and the EXIT trap closes it `❌ error` at the gate's end, as the comment marks the stage (FR-RUNSUMMARY-003, FR-RUNSUMMARY-006). A stage that stops the run never returns here (`stop_for_user` exits), so its row is closed by `progress_stop`.
  - `report_failure`: right after `group_close`, `[ "$code" -eq 0 ] || runsum_stop_reason "$FAIL_REASON"` (a helper in `runsummary.sh` that maps the reason with the same `case` as `progress_stop`; shared function `stop_outcome <reason>` printing `state<TAB>text`, used by both, so the mapping stays in one place), then `runsum_write`, before the `return 0` for a successful or `--no-push` run. A run that ends normally (code 0, loop `done` or `--until`) writes the table here too. A stop by `stop_for_user` exits 0 and reaches the same trap, with its row already closed.
  - the INT/TERM trap: `runsum_end "❌ error"; runsum_write` after `progress_settle`.
- Ordering: `runsum_write` runs once, in the EXIT trap (or the INT/TERM trap, which clears the EXIT trap first), so the table is written by every way a run ends: normal end, stop, `die`, a failing command under `set -e` (TC-011, TC-012), a signal.
- Failure handling: nothing in `runsummary.sh` can change the exit status: `runsum_write` returns 0, a failed write is only logged, and `report_failure`'s `code` is read first (`$?` at its top, unchanged).

### The before hook is not part of the first attempt (#140, FR-RUNSUMMARY-013)

`group_open "$stage" 1` stays before the hook, so the hook's output is inside the attempt's log group (FR-LOGGROUP-007) and the row and the running line exist from the start. Its start time is then replaced: the attempt's start is unknown while the hook runs and is set to the clock when the hook returns. Retries open their own groups after the hook and are unaffected.

- `factory.sh`, new function `run_before_hook <stage>`, replacing `run_hook before "$stage"` in the main loop (line ~1325). When `hook_before_<stage>` is not declared (`declare -F`) it returns at once: no extra write, nothing changes (TC-005). Otherwise:
  1. `runsum_restart -` and `progress_restart hold`: the open row's `start` becomes `-`; the running stage's `t0` becomes `null`.
  2. `run_hook before "$stage"`. When it fails, `set -e` ends the run as before (same exit code, same stop comment); the attempt's start is still unknown, so the EXIT trap's `❌ error` row shows `—` and the comment line has no duration (FR-RUNSUMMARY-011), never the hook's time (TC-006).
  3. `runsum_restart` and `progress_restart`: `start` and `t0` become `runsum_now`.
- `runsummary.sh`: `runsum_restart [time]` rewrites the `start` (column 4) of the open row (`$5 == "" && $6 == ""`) with `time`, default `runsum_time`; only when `runsum_active`; same awk-and-`mv` form as `runsum_end`; never fails the run.
- `progress.sh`: jq definition `restart($n; $hold)`: for the stage `$n` in state `running`, `.t0 = (if $hold then null else clock end)` (`clock` as in `closet`; an unreadable clock gives `null`, so the duration is unknown). `progress_restart <stage> [hold]` applies it with `progress_apply`. `closet` already makes `secs` unknown when `t0` is null, and `running` keeps `secs` for a resumed stage, so a resumed first attempt adds only its own time (TC-008).
- Only the stage's first attempt is affected; `run_stage` and `stage_implement` retries do not run the hook.
- `core/docs/WORKFLOW.md`: the duration definition says that the hooks before and after a stage are excluded. `CHANGELOG.md`: entry in the unreleased section naming the before hook and the stage duration.

### Concurrency, compatibility

One run per issue; the attempt list file belongs to the run, written by the main process only (`group_open` is called by the main process: reviewers in the background never open groups). A supervisor relaunch is a new run with its own table starting at its first stage (TC-004). Older progress comments are read with `secs` as unknown, so their finished lines show no duration until the stage runs again in a new section; the table of a run is unaffected. Stop comments, labels, exit statuses, the log and its groups are unchanged.

### Known limits

- A stage attempt retried because of a blocked report (not a gate failure) is closed as `❌ gate failed` when its retry opens: the functional table has only those two results for a followed attempt.
- A run killed without a trap (SIGKILL, power loss) writes no table; its running line stays `running` in the comment until the next run's `progress_start` settles it with an unknown duration (no duration shown).
- Sub-second precision is not kept; durations are whole seconds.
- TC-017 (attempt without a start time): in the table, an attempt whose start or end is not an integer reads `—`; the test makes the clock unreadable for that attempt (`FACTORY_CLOCK` holding a non-number) and also feeds a legacy comment without `secs` for the comment line.

## Refactoring

- `stop_outcome <reason>` (state and text of a stop reason) is extracted from `progress_stop` so that the comment and the table use one mapping. Reason: FR-RUNSUMMARY-003 requires the table's result to equal the stop table of FR-PROGRESS-009. Scope: `progress_stop` and `runsummary.sh`. Risk: low; the existing `tests/progress-comment.test.sh` cases cover every reason.

## Files to change

- `core/bin/runsummary.sh` (new)
- `core/bin/lib.sh`: `group_open` call, `format_duration`.
- `core/bin/progress.sh`: `secs`/`t0`, `closet`, `dur`, `mdline`, `progress_update` argument, `stop_outcome`, `progress_stop`.
- `core/bin/factory.sh`: source, main loop, `report_failure`, INT/TERM trap.
- `core/docs/WORKFLOW.md`: the run summary table (heading `Stages of #<issue>`, columns, results, the empty line, local runs, failure to write) and the stage durations (definition, format, comment lines).
- `docs/OPERATING.md`: reading a run's summary page and the durations in the progress comment.
- `CHANGELOG.md`: entry in the newest unreleased section.
- `tests/run-summary.test.sh` (new), `tests/progress-comment.test.sh` (new cases).
- If the installer copies a fixed list of files of `core/bin`, add `runsummary.sh` to it (check `install.sh` and `core/bin/update.sh`).

## Test files per test case

| TC | File |
|---|---|
| TC-008 | `tests/run-summary.test.sh` (unit: source `core/bin/progress.sh` and `lib.sh`, call `format_duration`) |
| TC-021, TC-022 | `tests/progress-comment.test.sh` (unit: `progress_render` on literal JSON with `secs`) |
| TC-001–TC-007, TC-009–TC-017 | `tests/run-summary.test.sh` (integration: real `factory run`, stub `gh` and `claude`, `FACTORY_CLOCK` file advanced by the stubs) |
| TC-018–TC-020, TC-023, TC-024 | `tests/progress-comment.test.sh` (integration) |
| TC-025 | `tests/run-summary.test.sh` (static: keywords in WORKFLOW.md, OPERATING.md, CHANGELOG.md) |

## Files to change for #140

- `core/bin/factory.sh`: `run_before_hook`, main loop.
- `core/bin/runsummary.sh`: `runsum_restart`.
- `core/bin/progress.sh`: `restart`, `progress_restart`.
- `core/docs/WORKFLOW.md`, `CHANGELOG.md`.

Tiers: supervisor, workflow templates, prompts, skills, API contract: not affected. No persistence change (`t0` is an existing key). No migration.

| TC (#140) | File |
|---|---|
| TC-001, TC-003 to TC-006, TC-008 | `tests/run-summary.test.sh` |
| TC-002 | `tests/progress-comment.test.sh` |
| TC-007 | `tests/static.test.sh` |

## Technical IDs

- **TS-RUNSUMMARY-001** (`runsum_write`: heading, columns, one row per attempt, empty-run line, link per attempt, local run writes nothing): FR-RUNSUMMARY-001, FR-RUNSUMMARY-002, FR-RUNSUMMARY-005, FR-RUNSUMMARY-007, FR-RUNSUMMARY-008.
- **TS-RUNSUMMARY-002** (attempt list file: `runsum_begin` in `group_open`, `runsum_end` in the main loop, `runsum_stop` through the shared `stop_outcome`): FR-RUNSUMMARY-002, FR-RUNSUMMARY-003, FR-RUNSUMMARY-004.
- **TS-RUNSUMMARY-003** (write in the EXIT and INT/TERM traps, crash rows as `❌ error`, one-line failure to write, never changes the outcome): FR-RUNSUMMARY-006, FR-RUNSUMMARY-009.
- **TS-RUNSUMMARY-004** (`secs`/`t0` in the progress JSON, `closet`, `dur`, `mdline`; `format_duration`; unknown durations): FR-RUNSUMMARY-004, FR-RUNSUMMARY-010, FR-RUNSUMMARY-011.
- **TS-RUNSUMMARY-005** (documentation and changelog): FR-RUNSUMMARY-012.
- **TS-RUNSUMMARY-006** (`run_before_hook`, `runsum_restart`, `progress_restart`: the before hook is outside the first attempt's start; unknown start when the hook fails; documentation and changelog): FR-RUNSUMMARY-013, FR-RUNSUMMARY-004, FR-RUNSUMMARY-010, FR-RUNSUMMARY-011.

## Manual follow-ups

None required. Writing to `GITHUB_STEP_SUMMARY` needs no workflow change or permission.

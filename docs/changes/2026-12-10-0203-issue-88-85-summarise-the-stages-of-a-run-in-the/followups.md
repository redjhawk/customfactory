# Follow-ups of #88

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Exclude the before hook from a stage's first-attempt duration

Issue: https://github.com/redjhawk/customfactory/issues/140

**Problem:** `core/bin/factory.sh:1324-1325` calls `group_open "$stage" 1` (which starts the run-summary row and the comment's `t0`) before `run_hook before "$stage"`. Attempt-1 durations therefore include the before hook. Retries (run_stage, stage_implement) do not run it. FR-RUNSUMMARY-004 measures from the agent's start, and technical.md:32 says hooks are not counted.

**Suggested work:** run `run_hook before` before `group_open` in the main loop, or reset the row's start and `t0` after the hook. Add a test with a slow `hook_before_tests`. Otherwise, document in technical.md and WORKFLOW.md that the before hook is counted.

**If left as is:** In a project with a slow `hook_before_<stage>` (for example one that starts services), every attempt-1 row and comment duration is inflated by the hook's time and cannot be compared with retries of the same stage. This contradicts FR-RUNSUMMARY-004 and technical.md:32.

## R1-03 `core/bin/runsummary.sh:42-45`: `runsum_end` takes an optional `[end]` that no caller pass

`core/bin/runsummary.sh:42-45`: `runsum_end` takes an optional `[end]` that no caller passes. Drop it and its mention in technical.md:43 unless the R1-01 fix starts using it.

## R1-04 `core/bin/factory.sh:159`: remove the redundant `runsum_end "❌ error";` from the INT/TERM

`core/bin/factory.sh:159`: remove the redundant `runsum_end "❌ error";` from the INT/TERM trap. `runsum_write` already closes the open row with that result (`core/bin/runsummary.sh:85`).

## R1-05 `core/bin/runsummary.sh:18-25` and `core/bin/progress.sh:159`: consider passing the gate's

`core/bin/runsummary.sh:18-25` and `core/bin/progress.sh:159`: consider passing the gate's end explicitly (to `runsum_end` and `progress_stage_end`) instead of letting `runsum_now` return the global RUNSUM_AT, so that the clock function has no hidden mode.

## R1-06 `core/bin/runsummary.sh:83`: add a short comment explaining why `runsum_write` tests `GITH

`core/bin/runsummary.sh:83`: add a short comment explaining why `runsum_write` tests `GITHUB_ACTIONS` itself instead of `runsum_active`. The summary is written even when there is no attempt list (no LOG_DIR), as required by FR-RUNSUMMARY-007.

# Issue #140 [#85 › #88] Exclude the before hook from a stage's first-attempt duration

**Problem:** `core/bin/factory.sh:1324-1325` calls `group_open "$stage" 1` (which starts the run-summary row and the comment's `t0`) before `run_hook before "$stage"`. Attempt-1 durations therefore include the before hook. Retries (run_stage, stage_implement) do not run it. FR-RUNSUMMARY-004 measures from the agent's start, and technical.md:32 says hooks are not counted.

**Suggested work:** run `run_hook before` before `group_open` in the main loop, or reset the row's start and `t0` after the hook. Add a test with a slow `hook_before_tests`. Otherwise, document in technical.md and WORKFLOW.md that the before hook is counted.

**If left as is:** In a project with a slow `hook_before_<stage>` (for example one that starts services), every attempt-1 row and comment duration is inflated by the hook's time and cannot be compared with retries of the same stage. This contradicts FR-RUNSUMMARY-004 and technical.md:32.

Part of #88. From review finding R1-02 on #139 (`docs/changes/2026-12-10-0203-issue-88-85-summarise-the-stages-of-a-run-in-the/followups.md`).

## Comments by trusted authors


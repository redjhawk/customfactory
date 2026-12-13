# Test cases: exclude the before hook from a stage's first-attempt duration (#140)

Harness: the offline harness of `tests/run-summary.test.sh` and `tests/progress-comment.test.sh` (stub `gh` and `claude`, bare origin, `factory run` for real). In Actions mode `GITHUB_ACTIONS=true` and `GITHUB_STEP_SUMMARY` points to a temp file; local mode unsets both. Durations come from the controllable clock of the existing run-summary tests (stubs advance it by fixed amounts), so the expected values are literals from the specification. The slow hook is a `hook_before_tests` that advances the clock by 180 s and prints a marker line `BEFORE-HOOK-OUTPUT`. "Summary" is the content of `$GITHUB_STEP_SUMMARY`; "comment" is the body sent to the stub `gh issue comment`/edit.

Proposed files: extra cases in `tests/run-summary.test.sh` (TC-001 to TC-006, TC-008), `tests/progress-comment.test.sh` (TC-002) and `tests/static.test.sh` (TC-007).

| TC | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-001 | FR-RUNSUMMARY-013, FR-RUNSUMMARY-004, UC-RUNSUMMARY-004 | integration | Given Actions mode, `hook_before_tests` taking 180 s, and a `tests` agent plus gate taking 240 s that passes. When `factory run` ends. Then the summary has the row `tests · 1 · 1 · ✅ · 4m` and no row with `7m`. | Hook time longer than a minute boundary; first attempt only |
| TC-002 | FR-RUNSUMMARY-013, FR-RUNSUMMARY-010, UC-RUNSUMMARY-004 | integration | Given the TC-001 scenario. When the run ends. Then the comment holds the line `✅ tests (4m)`, and no comment body sent to `gh` during the run holds `(7m)`. | Intermediate comment edits as well as the final one |
| TC-003 | FR-RUNSUMMARY-013, UC-RUNSUMMARY-004 | integration | Given the TC-001 scenario. When the run's output is read. Then the line `BEFORE-HOOK-OUTPUT` appears after the `::group::tests · attempt 1 · round 1` line and before the next `::endgroup::`. | Output inside the group, not before it |
| TC-004 | FR-RUNSUMMARY-013, FR-RUNSUMMARY-004, UC-RUNSUMMARY-004 (2a) | integration | Given the slow hook, `tests` failing its gate on attempt 1 (agent plus gate 180 s) and passing on attempt 2 (300 s). When the run ends. Then the summary has `tests · 1 · 1 · ❌ gate failed · 3m` and `tests · 2 · 1 · ✅ · 5m`, the hook ran once, and the comment line is `✅ tests (8m)`. | Retry does not run the hook; both attempts measured alike |
| TC-005 | FR-RUNSUMMARY-013, UC-RUNSUMMARY-004 (1a) | integration | Given no `hook_before_tests` and `tests` taking 240 s. When the run ends. Then the row is `tests · 1 · 1 · ✅ · 4m`, the same as before this change. | No hook: unchanged |
| TC-006 | FR-RUNSUMMARY-013, FR-RUNSUMMARY-006, UC-RUNSUMMARY-004 (5a) | integration | Given a `hook_before_tests` that prints `BEFORE-HOOK-OUTPUT`, advances the clock by 180 s and exits non-zero. When the run ends. Then the stage stops as it did before this change (same exit code and stop comment as a run with an instant failing hook), `BEFORE-HOOK-OUTPUT` is in the output inside the stage's group, and no duration of 3m (or any hook time) appears in the summary row or the comment line for `tests`. | Failing hook; no duration from hook time |
| TC-007 | FR-RUNSUMMARY-013 | integration | Given the repository files. When `core/docs/WORKFLOW.md` and `CHANGELOG.md` are searched. Then the duration definition in WORKFLOW.md says that the hooks before and after a stage are excluded, and the top (unreleased) section of CHANGELOG.md has an entry mentioning the before hook and the stage duration. | Static documentation check (`tests/static.test.sh` style) |
| TC-008 | FR-RUNSUMMARY-013, FR-RUNSUMMARY-004, UC-RUNSUMMARY-004 | integration | Given the slow before hook on a stage that is a resumed first attempt (a second run starting at `tests`, whose earlier stages passed in run 1). When run 2 ends. Then run 2's summary has `tests · 1 · 1 · ✅ · 4m` and the comment line `✅ tests (4m)`; the earlier stages keep their literal durations. | Resumed run; durations of earlier stages untouched |

## Coverage

| FR | Cases |
|---|---|
| FR-RUNSUMMARY-013 | TC-001 to TC-008 |

| UC | Cases |
|---|---|
| UC-RUNSUMMARY-004 | TC-001 to TC-006, TC-008 |

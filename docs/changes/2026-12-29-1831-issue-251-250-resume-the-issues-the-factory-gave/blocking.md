# Blocking review findings (round 1)

## R1-01 [spec] `core/bin/supervisor.mjs:1294`

TC-029 (FR-UPDRETRY-009, FR-UPDRETRY-016): "Given a refused dispatch of the first eligible issue and one more place ... the refused start leaves no busy place for the same pass beyond what was really started." In main(), `free -= retries.resume.length` and `busy += retries.resume.length` are applied, and the new-issue queue (`candidates`/`launches`) is planned, before `updateRetryIssue` runs at line 1365. When the dispatch is refused, `d.failed` is set but the decision stays `busy: true`, the place it took is not given back, so a launchable new issue that could have used it is not launched in that pass and `queue: N of M in development` counts a run that never started. Fix: run the update-retry dispatches before planning the new-issue queue (or after acting, return `free`/`busy` for each failed retry and let the queue use it), and set `busy: false` on a failed retry decision.

Triage: Confirmed in core/bin/supervisor.mjs: `free`/`busy` are reduced by `retries.resume.length` (lines 1294-1295) and new launches are cut to `free` (line 1353) before `updateRetryIssue` runs (line 1365); a refused dispatch only sets `d.failed`, keeps `busy: true` and never gives its place back, against TC-029 (FR-UPDRETRY-009, 016). No test in tests/ covers TC-029, so the suite does not catch it.


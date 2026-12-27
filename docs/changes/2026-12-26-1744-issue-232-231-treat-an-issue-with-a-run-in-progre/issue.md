# Issue #232 [#231] Treat an issue with a run in progress as busy, and a run cancelled before any step as never run

Part of #231

**Outcome**
The owner can trust the supervisor's count of issues in development: an issue whose run is working is never shown as cancelled by hand or as free, so the factory never runs more issues at once than `FACTORY_MAX_ACTIVE`.

**Situation**
`relevantRuns` (`core/bin/supervisor.mjs`) gives `decide()` the unfinished runs and the latest run that ran its job. It walks the runs newest first and stops at the first cancelled run that has a job, and it takes a run with a job as one that ran. A run cancelled while it waited in the issue's concurrency group has a job with no steps. With two owner comments in a row (#212, 2026-12-25) the newer run is cancelled that way while the older one keeps running: the supervisor showed `cancelled by hand, waiting for the owner`, counted the issue as free and the queue showed `3 of 2` with four runs working. The time-limit rule of 1.4.0 (a cancelled run whose job ran for the whole limit is retried like a crash) stays as it is.

**Visible behavior**
- An issue has a run queued or in progress, and newer runs that were cancelled → the summary shows `a run is queued or in progress`; the issue takes one place in development.
- A run whose job was cancelled before it ran any step → it counts as never run: the supervisor reads the run before it, as for a run cancelled with no job.
- A run cancelled by hand after its job ran steps, short of the time limit → `cancelled by hand, waiting for the owner`, as today.
- A run cut by its job's time limit → retried like a crash, as today.
- While an issue's run is working, the queue never launches another issue in its place.

**Decision rules**
1. An issue with any run not completed is busy, whatever the runs created after it.
2. A cancelled run counts as run only when its job ran at least one step; otherwise it is skipped like a run cancelled while queued.
3. Among the completed runs, the one `decide()` reads is the latest that counts as run.
4. The rules on time limits and on an owner comment that started no run are unchanged: an owner comment whose only run was cancelled before any step is relaunched once, as today.

**Acceptance examples**
- Runs: A in progress (created 18:40:18), B cancelled with 0 steps (created 18:41:00) → `a run is queued or in progress`, busy.
- Runs: A completed success, B cancelled with 0 steps → `last run success, no stop` (A is read).
- Runs: A cancelled after 5 of 7 steps, 12 minutes, time limit 240 → `cancelled by hand, waiting for the owner`.
- Runs: A cancelled after 240 minutes, time limit 240 → retried like a crash.
- Two issues running, `FACTORY_MAX_ACTIVE=2`, one of them with a newer run cancelled with 0 steps → `queue: 2 of 2 in development`, nothing launched.

**Feature path**
1. On an issue in the factory, post two owner comments a few seconds apart, so that the second run waits in the concurrency group and is cancelled.
2. While the first run works, run `factory supervise --dry-run` → the issue shows `a run is queued or in progress` and counts in development; no extra issue is launched.
3. Cancel a run by hand after it started its steps and run the supervisor again → `cancelled by hand, waiting for the owner`.

**Out of scope**
- Stopping two close owner comments from starting two runs: the workflow's concurrency group already keeps one at a time.
- Changing `FACTORY_MAX_ACTIVE` or the queue order.

**Documentation**
- `core/docs/WORKFLOW.md`, *Supervisor*: say that a run cancelled before its job ran any step (waiting in the concurrency group) counts as never run, and that an issue with a run in progress is in development whatever newer runs were cancelled.
- A `changelog.d/` fragment: "The supervisor no longer takes an issue whose run is working for one cancelled by hand when a newer run of it was cancelled while waiting, so it never launches more issues than FACTORY_MAX_ACTIVE."

**Depends on**
- nothing.


## Comments by trusted authors

### redjhawk at 2026-12-27T07:27:40Z

The checks of PR #239 have finished and all pass. Continue with the merge.


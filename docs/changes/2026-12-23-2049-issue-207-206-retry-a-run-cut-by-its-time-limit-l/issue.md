# Issue #207 [#206] Retry a run cut by its time limit like a crash

Part of #206

**Outcome**
The owner's queue keeps moving when a factory run runs out of time: the supervisor retries it like any other crash, instead of leaving the issue, its request and every other request waiting forever.

**Situation**
The factory workflow's job has a time limit (`timeout-minutes`, 240 in this project). When a run reaches it, GitHub ends the job and the run with the conclusion `cancelled`, the same conclusion as a run the owner cancels by hand; it never reports `timed_out` for it. The supervisor treats a run that ended in `failure` or `timed_out` without a stop marker as a crash (relaunch after 15, 30 and 45 minutes, then a repair once the retries are spent), but answers `last run cancelled, no stop` for a cancelled one and does nothing. Since the issue keeps its stage label, its request keeps the focus and the use cases of every other request wait (`request #N comes first`). Observed with #129: run 50954555244 started 02:30:28 and ended 06:30:45, exactly 240 minutes, and the queue stood still for 38 hours until the owner commented.

Settled with the owner: a run cut by its time limit gets exactly the crash treatment, with the same waits, the same retry count and the repair at the end; nothing new. A run cancelled by hand is still never relaunched; only its reason in the supervisor's summary changes.

**Visible behavior**
- A factory run whose job was ended by its time limit, with no stop marker after it → the supervisor treats it as a crash: it relaunches the issue after 15, 30 and 45 minutes and starts a repair once those retries are spent, exactly as for a run that failed.
- A factory run cancelled by hand (it ended before its time limit) → the supervisor does not relaunch it; its summary line for the issue reads `cancelled by hand, waiting for the owner` instead of `last run cancelled, no stop`.

**Decision rules**
1. A cancelled run counts as cut by its time limit when its job ran for at least the job's time limit; any other cancelled run counts as cancelled by hand.
2. A run cut by its time limit is handled exactly like a run that ended in `failure` (crash): same waits, same retry count, same repair after the retries are spent.
3. A run cancelled by hand is never relaunched by the supervisor and is not counted as busy, as today; only its reason text changes.
4. A stop marker reported after the run still wins over both rules, as today.
5. A cancelled run that never ran its job (cancelled while queued) keeps today's handling.

**Acceptance examples**
- Last run cancelled, its job ran 240 minutes, limit 240, no stop marker, 20 minutes ago → relaunch (crash, first retry).
- Same run, 5 minutes ago → no action yet, waiting for the first retry time.
- Same situation after three counted relaunches on the same stage and round → repair.
- Last run cancelled after 37 minutes, limit 240 → no relaunch; summary `cancelled by hand, waiting for the owner`.
- Last run cancelled at 240 minutes but a `blocked` stop marker came after it → handled by the stop marker, as today.
- `factory supervise --dry-run` on the #129 situation (cancelled at 240 minutes, stage label, no stop) prints a relaunch, not `last run cancelled, no stop`.

**Feature path**
1. A factory run reaches the job's time limit → GitHub ends it as cancelled.
2. The next supervisor pass → its summary shows the issue as a crash waiting for its retry; 15 minutes later it relaunches the issue with its usual relaunch comment.
3. The owner cancels a run by hand → the next supervisor pass shows `cancelled by hand, waiting for the owner` for that issue and launches nothing for it.

**Out of scope**
- Raising or changing the job's time limit (`timeout-minutes`): unchanged.
- Making a run resume faster or split long stages so it fits the limit: a separate change if timeouts recur.
- Commenting on the issue when a run is cancelled by hand: the owner chose the summary reason only.
- Freeing the request focus when a run is cancelled by hand: the request keeps the focus, as today.

**Documentation**
- `core/docs/WORKFLOW.md`, section *Supervisor and repair*: say that a run ended by the job's time limit (which GitHub reports as cancelled) is resumed like a crash, and that a run cancelled by hand is never relaunched and shows `cancelled by hand, waiting for the owner` in the summary.
- A `changelog.d/` fragment: "The supervisor retries a factory run cut by its job's time limit like a crash, instead of leaving the queue stuck; a run cancelled by hand says so in the summary."

**Depends on**
- nothing


## Comments by trusted authors


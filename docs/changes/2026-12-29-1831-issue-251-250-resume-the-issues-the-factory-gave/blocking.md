# Blocking review findings (round 2)

## R2-01 [spec] `core/bin/supervisor.mjs:1330`

FR-UPDRETRY-010: "no new issue is launched while an issue eligible for an update retry is left without a place." The R1-01 fix gives the place of a refused update retry back to the new-issue queue (`free += 1`) even when `retries.waiting` still holds eligible issues that had no place. Example: FACTORY_MAX_ACTIVE=1, #10 and #11 eligible, #10 takes the place and its dispatch is refused: `free` becomes 1 and a new issue is launched in that place while #11 is listed as `waiting for a place to try again after the update`. Fix: give the freed place to the next waiting update retry (resume it in the same loop), or at least not return it to the queue while `retries.waiting` is not empty. The technical spec step 4 should then say which one.

Triage: Confirmed in core/bin/supervisor.mjs:1326-1333: a refused update retry does `free += 1` whatever `retries.waiting` holds, so the queue at line 1344 can launch a new issue while another eligible issue was left `waiting for a place` (MAX_ACTIVE=1, #10 refused, #11 waiting). This breaks FR-UPDRETRY-010. Technical step 4 gives the place back unconditionally, but the functional requirement comes first. Simplest fix: return the place to the new-issue queue only when `retries.waiting` is empty; otherwise keep `free` unchanged (the waiting retry gets it next pass). Still lower `busy` so the count stays right.

## R2-02 [spec] `core/bin/supervisor.mjs:1318`

TC-029 / technical step 3-4: the queue line must count "only the runs started". When the probe fails, `runProbe` turns each resumed update retry into `action: 'none', busy: false`, but `busy` and `free` were already raised/lowered by `retries.resume.length` (lines 1294-1295) and are not given back, so `queue: N of M in development` still counts the retries that were never started, and the decision line says `free` while the count says busy. Same defect R1-01 fixed for a refused dispatch, left on the probe-failure path. Fix: in the probe-failure map, for each `update-retry` turned into `none`, do `busy -= 1; free += 1` (launches are blocked anyway on a failed probe, so only the count changes).

Triage: Confirmed: lines 1294-1295 count every resumed retry as busy, and the probe-failure map at line 1318 turns them into `none`/`busy: false` without giving the count back. `queue: N of M in development` then counts retries that never started and contradicts their own decision lines (technical steps 3-4, TC-029: count only runs started). Fix in the same lines as R2-01: for each `update-retry` turned into `none` on a failed probe, `busy -= 1` (and `free += 1`; launches are blocked anyway).


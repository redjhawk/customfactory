# Follow-ups of #277

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `core/bin/supervisor.mjs:1493-1530` keeps a bare block left over from the remov

**Problem:** `core/bin/supervisor.mjs:1493-1530` keeps a bare block left over from the removed `if (free > 0)`, which adds a level of indentation.

**Suggested work:** remove the braces and de-indent the body, checking that none of the block-scoped names (`requestOf`, `openByNumber`, `walk`, `plan`, `ready`, `listedNumbers`, `silent`) clash with names later in the function.

## R1-02 Problem:** `core/bin/supervisor.mjs:1492-1523` checks `launchable` in three places (`aiLin

**Problem:** `core/bin/supervisor.mjs:1492-1523` checks `launchable` in three places (`aiLines`, `ready`, the assignment block).

**Suggested work:** put all launch-only work under one `if (free > 0)` / `else`, with `aiRequestLines` in the same branch, and drop the extra name if it no longer helps. Do this together with the simplification in R1-03.

## R1-03 Problem:** `core/bin/supervisor.mjs:1512-1523` builds `ready` with `launchable ? [] : ...`

**Problem:** `core/bin/supervisor.mjs:1512-1523` builds `ready` with `launchable ? [] : ...` and then checks `if (launchable)` again.

**Suggested work:** use one `if (launchable) { ... } else { ready = plan.candidates.map(...) }`, with `ready` declared with `let` before it.

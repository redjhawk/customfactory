# Follow-ups of #276

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** `holdReason` (`core/bin/supervisor.mjs:779`) re-implements the `not launched` r

**Problem:** `holdReason` (`core/bin/supervisor.mjs:779`) re-implements the `not launched` reason order of `launchCandidates`/`gateByPriority` (author, excluding label, factory-hold, skip label, request priority).

**Suggested work:** extract one shared reason function and call it from both places, or add a test that checks both give the same reason for the same issue.

## R1-03 Problem:** `ownerWaits` (`core/bin/supervisor.mjs:802`) mixes the path walk (visit/step re

**Problem:** `ownerWaits` (`core/bin/supervisor.mjs:802`) mixes the path walk (visit/step recursion, a per-waiter memo, a `splits` set changed as a side effect) with the aggregation into blocked/held/cycles.

**Suggested work:** move the walk into a named helper that returns `{goesOn, held, cycles}` and split info, and keep `ownerWaits` for the aggregation.

## R1-04 Problem:** the `ownerWaits` parameter `holdReason` (`core/bin/supervisor.mjs:802`, call si

**Problem:** the `ownerWaits` parameter `holdReason` (`core/bin/supervisor.mjs:802`, call site in `main`) has the same name as the exported `holdReason` function and is renamed locally to `heldWhy`.

**Suggested work:** name the parameter `heldBy` in the signature and at the call site.

## R1-05 Problem:** the `{ goesOn, held, cycles }` results are built inline in four places in `owne

**Problem:** the `{ goesOn, held, cycles }` results are built inline in four places in `ownerWaits` (`core/bin/supervisor.mjs:804-842`), and one `GOES_ON` instance is shared across uses.

**Suggested work:** add small constructors such as `goesOn()` and `stops({ held, cycles })`, and freeze `GOES_ON` or build a new one each time.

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

## R2-01 Problem:** the rule that an unreadable dependency state lets the path go on is written twi

**Problem:** the rule that an unreadable dependency state lets the path go on is written twice: `ownerBlockers` throws on an `UNKNOWN` state (`core/bin/supervisor.mjs:1274-1275`), and `ownerWaits` also checks `deps.some(... 'UNKNOWN')` (`core/bin/supervisor.mjs:844`).

**Suggested work:** keep one of them. Either drop the `UNKNOWN` check in `ownerWaits` and leave the throw in `ownerBlockers`, or have `ownerBlockers` return the list (still throwing when the native read fails) and keep the check.

## R2-02 Problem:** `nativeBlockers` and `readNativeBlockers` (`core/bin/supervisor.mjs:1212-1224`)

**Problem:** `nativeBlockers` and `readNativeBlockers` (`core/bin/supervisor.mjs:1212-1224`), plus `blockers`, `ownerBlockers` and `allBlockers` in `awaitedReaders` (`core/bin/supervisor.mjs:1260-1277`), are near-duplicate names for one read of the dependencies.

**Suggested work:** use a single reader that returns `{ list, nativeFailed }` and let `blockersOf`, `blockers` and `ownerBlockers` each work out their own view from it.

## R3-03 Problem:** a local debug run of the test harness left `.rs-debug/` in the repository root,

**Problem:** a local debug run of the test harness left `.rs-debug/` in the repository root, and the pipeline committed it (commit ad3729d, PR #294).

**Suggested work:** add `.rs-debug/` to `.gitignore` (or make the harness write its debug run under `$TMPDIR`) so a later run cannot commit it again. File: `.gitignore`.

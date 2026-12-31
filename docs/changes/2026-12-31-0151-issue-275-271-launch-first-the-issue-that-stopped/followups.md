# Follow-ups of #275

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-03 Problem:** the launchQueue comparator (core/bin/supervisor.mjs:615-622) nests a ternary on

**Problem:** the launchQueue comparator (core/bin/supervisor.mjs:615-622) nests a ternary on `group(a) === 1` inside an `||` chain with magic group numbers and repeats `prio(a) - prio(b)` and `a.number - b.number`.

**Suggested work:** name the groups (`BASE_BUG`, `AWAITED`, `REST`) or split into two named comparators (`byAwaited`, `byRest`).

## R1-04 Problem:** awaitedIssues (core/bin/supervisor.mjs:735) repeats the try/catch/onError patte

**Problem:** awaitedIssues (core/bin/supervisor.mjs:735) repeats the try/catch/onError pattern for subIssues and blockers.

**Suggested work:** extract a small `safeRead(read, n)` helper that returns null and calls onError on failure.

## R1-05 Problem:** main() (core/bin/supervisor.mjs:~1497) gains the awaited walk, silent lines and

**Problem:** main() (core/bin/supervisor.mjs:~1497) gains the awaited walk, silent lines and waiter suffix mapping without unit coverage, and holds both `awaited` (Map) and `awaitedReady` (Set), easy to confuse.

**Suggested work:** move the silent-line and suffix mapping into a tested helper next to awaitedReason, and rename the Map to `awaitedWaiters`.

## R1-06 Problem:** the header comment paragraph about awaited issues (core/bin/supervisor.mjs:39-4

**Problem:** the header comment paragraph about awaited issues (core/bin/supervisor.mjs:39-44) is a single chained sentence.

**Suggested work:** split it into short sentences matching the rest of the header.

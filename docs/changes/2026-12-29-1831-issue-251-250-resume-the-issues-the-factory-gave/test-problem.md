# Locked test problem

## `tests/update-retry.test.sh`, case "TC-029 one place, the start of #10's update retry refused, no retry waiting: the queue counts 0 busy and #50 gets the place"

The case asserts both `add summary_line 'queue: 0 of 1 in development'` (an **exact** line, `grep -qxF`) and `add dispatched 50` (#50 is launched in the same pass).

These two cannot hold together. When the pass has a candidate to launch, the supervisor's queue line always carries the order of the queue after the count: `queue: 0 of 1 in development; order #50`. That format exists on the base branch and is required by another locked test, `tests/supervisor.test.mjs:1975` (`'queue: 1 of 2 in development; order #300'` for a single candidate); `tests/ai-requests.test.sh:366` parses it too.

The implementation does what the case means: the actual output is

```
#10 update retry failed to start: HTTP 422: dispatch refused
queue: 0 of 1 in development; order #50
#50	launch	it is the only candidate
```

so the count is 0 busy and #50 gets the place. Every other case of the suite passes.

Fix: replace `add summary_line 'queue: 0 of 1 in development'` by `add summary_has 'queue: 0 of 1 in development'` (as the failed-probe case of TC-029 already does), or by `add summary_line 'queue: 0 of 1 in development; order #50'`.

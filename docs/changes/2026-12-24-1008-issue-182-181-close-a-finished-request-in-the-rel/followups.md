# Follow-ups of #182

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-03 Problem:** `closePlan(request, …, closedAfter)` in `core/bin/supervisor.mjs:616` takes a `

**Problem:** `closePlan(request, …, closedAfter)` in `core/bin/supervisor.mjs:616` takes a `request` parameter it never reads, and its `closedAfter` parameter shadows the module function `closedAfter` (line 945).

**Suggested work:** drop the `request` parameter and the `{ number }` argument at line 984, and rename the parameter (e.g. `reopened`). Update the unit tests that call `closePlan`.

## R1-04 Problem:** `closeFinishedRequests` in `core/bin/supervisor.mjs:961` mixes reading (descend

**Problem:** `closeFinishedRequests` in `core/bin/supervisor.mjs:961` mixes reading (descendants, pull requests, releases, comments, events), the decision and the writes (comment, milestone, close) in one loop, with a lazy cache for the releases.

**Suggested work:** move the reads into a `readRequest(...)` step and the writes into a `closeRequest(...)` step, so the loop only connects them.

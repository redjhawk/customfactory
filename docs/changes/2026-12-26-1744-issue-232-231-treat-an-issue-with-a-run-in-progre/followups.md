# Follow-ups of #232

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** `runJobs()` (`core/bin/supervisor.mjs:684-691`) swallows every error with a bar

**Problem:** `runJobs()` (`core/bin/supervisor.mjs:684-691`) swallows every error with a bare `catch {}`. gh's own stderr shows when the request fails, but an answer that cannot be parsed leaves no trace.

**Suggested work:** log a short `console.error` line naming the run id, the way the ranking failure is logged (`core/bin/supervisor.mjs:760`).

## R1-04 Problem:** in `tests/supervisor.test.mjs` (TC-014, around lines 1644-1670), a separate tes

**Problem:** in `tests/supervisor.test.mjs` (TC-014, around lines 1644-1670), a separate test checks `dry.queue` for the TC-011 state with the same flags as the loop case for TC-011.

**Suggested work:** move the queue assertion into the loop's TC-011 case (for example, an optional expected queue per row) and drop the separate test.

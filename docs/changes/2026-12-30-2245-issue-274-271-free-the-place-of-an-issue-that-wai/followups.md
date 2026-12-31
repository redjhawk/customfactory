# Follow-ups of #274

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** in the probe-failure branch, `core/bin/supervisor.mjs:1376-1378` decrements `bu

**Problem:** in the probe-failure branch, `core/bin/supervisor.mjs:1376-1378` decrements `busy` by hand for an ended wait, while update retries call `releasePlace()`. Places are adjusted in several places without one rule.

**Suggested work:** fold the two into one helper, or add a comment saying that a failed probe launches nothing, so `free` does not matter there.

## R1-02 Problem:** `core/bin/supervisor.mjs:1294` drops every error from `gh issue view` when it r

**Problem:** `core/bin/supervisor.mjs:1294` drops every error from `gh issue view` when it reads the state of the waited-for issue, so a lasting gh failure looks like an ordinary `waiting for #N`.

**Suggested work:** add the error's first line to the decision's `why` (for example `state of #N unreadable: ...`) and keep treating the issue as waiting.

## R1-03 Problem:** the header comment of `core/bin/supervisor.mjs` (lines 23-38) puts the place, o

**Problem:** the header comment of `core/bin/supervisor.mjs` (lines 23-38) puts the place, order and `FACTORY_MAX_ACTIVE=0` rules for ended waits inside one long queue paragraph.

**Suggested work:** move the ended-wait rules into their own short paragraph.

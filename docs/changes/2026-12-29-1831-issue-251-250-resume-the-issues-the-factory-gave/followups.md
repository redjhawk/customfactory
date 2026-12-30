# Follow-ups of #251

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-03 Problem:** the probe-failure map in `main()` (core/bin/supervisor.mjs:1340-1343) has two n

**Problem:** the probe-failure map in `main()` (core/bin/supervisor.mjs:1340-1343) has two near-identical branches, and `['relaunch','repair']` is repeated next to the `relaunches` filter (line 1332).

**Suggested work:** share one `retried = ['relaunch','repair','update-retry']` list and use a single expression that adds `busy: false` only for `update-retry`.

## R1-04 Problem:** the `gh issue comment ... --body-file -` + `FACTORY_MARKER` + `<!-- factory-sup

**Problem:** the `gh issue comment ... --body-file -` + `FACTORY_MARKER` + `<!-- factory-supervisor {json} -->` + `runLink()` composition is repeated in `relaunchIssue`, `giveUp` and twice in `updateRetryIssue` (core/bin/supervisor.mjs:339-349).

**Suggested work:** add a `supervisorComment(repo, issue, meta, text)` helper and use it in all of them.

## R1-05 Problem:** `$FACTORY_BIN/../VERSION` is read in core/bin/lib.sh:417 (`stop_marker`), in do

**Problem:** `$FACTORY_BIN/../VERSION` is read in core/bin/lib.sh:417 (`stop_marker`), in doctor.sh and in `factory version`.

**Suggested work:** add a `factory_version` helper in lib.sh so the location of VERSION is defined once, and use it in all three.

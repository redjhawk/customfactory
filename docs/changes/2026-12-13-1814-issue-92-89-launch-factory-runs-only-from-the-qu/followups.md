# Follow-ups of #92

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** the PR title prefix `ai-dev` is a literal in `core/bin/factory.sh:363` and `cor

**Problem:** the PR title prefix `ai-dev` is a literal in `core/bin/factory.sh:363` and `core/bin/factory.sh:860` (the branch prefix `ai-dev/issue-` is also repeated in factory.sh:65 and repair.sh:87,128).

**Suggested work:** define one constant in `core/bin/lib.sh` (for example `PR_TITLE_PREFIX=ai-dev`) and use it in both title lines.

## R1-03 Problem:** the stage-label rule is written twice: `core/bin/lib.sh:474` (`in_factory`, jq)

**Problem:** the stage-label rule is written twice: `core/bin/lib.sh:474` (`in_factory`, jq) and `core/bin/supervisor.mjs:251` (`isStageLabel`).

**Suggested work:** add a comment in each copy that points to the other, and add one shared test that runs the same label sets through both.

## R1-04 Problem:** `launchIssue` in `core/bin/supervisor.mjs:671` calls `execFileSync` directly in

**Problem:** `launchIssue` in `core/bin/supervisor.mjs:671` calls `execFileSync` directly instead of the `gh()` helper, and returns null or an error string.

**Suggested work:** add a `tryGh` helper (or a `gh` option) that returns `{ ok, error }`, and use it in `launchIssue` and `requestLookup`.

## R1-05 Problem:** `core/bin/supervisor.mjs:862` mutates each launch plan with `l.failed = launchI

**Problem:** `core/bin/supervisor.mjs:862` mutates each launch plan with `l.failed = launchIssue(...)`.

**Suggested work:** collect the outcomes in a separate Map (issue number → error) and read that Map when building the report lines (line 867). Do this together with the `{ ok, error }` change from R1-04.

## R2-02 Problem:** `freeSlots(decisions, maxActive)` in `core/bin/supervisor.mjs:280` is no longer

**Problem:** `freeSlots(decisions, maxActive)` in `core/bin/supervisor.mjs:280` is no longer called. main() computes `Math.max(0, max - busy)` inline at line 807, and the function's doc comment no longer describes the count.

**Suggested work:** make `freeSlots` take the busy count (decisions plus recently launched issues) and call it from main(), or remove it and its test in `tests/supervisor.test.mjs:208`.

## R2-03 Problem:** in `core/bin/supervisor.mjs:809`, when no place is free, the report's `left` ho

**Problem:** in `core/bin/supervisor.mjs:809`, when no place is free, the report's `left` holds only `fresh.skipped`. When a place is free (line 828), it also holds `listed.skipped` (hold and label skips) and is sorted.

**Suggested work:** build `left` the same way in both branches, for example `[...listed.skipped, ...fresh.skipped]` sorted by number, adding `plan.left` only when a plan was made.

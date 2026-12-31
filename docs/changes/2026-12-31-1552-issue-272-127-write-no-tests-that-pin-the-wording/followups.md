# Follow-ups of #272

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `evals/scenarios/review-standards-wording-test/scenario.sh:18` plants only a pr

**Problem:** `evals/scenarios/review-standards-wording-test/scenario.sh:18` plants only a presence check (`assert.match`), so the eval does not show the standards reviewer reporting a test that a phrase is absent (TC-013 corner case, FR-PROSETEST-009).

**Suggested work:** add a second planted test, e.g. `assert.doesNotMatch(spec, /in dollars/)`, and make `check` require a `test` finding asking to remove it too.

## R1-02 Problem:** `tests/gates.test.sh:475-478` enumerates TC-007..TC-016 only to satisfy a red g

**Problem:** `tests/gates.test.sh:475-478` enumerates TC-007..TC-016 only to satisfy a red gate installed before #272.

**Suggested work:** once the installed factory has the new red gate, shorten the comment to say that the review-checked cases are listed in testcases.md, without enumerating IDs.

## R1-03 Problem:** `core/bin/gates.sh:157` runs `review_checked_cases 2>/dev/null || true`, hiding

**Problem:** `core/bin/gates.sh:157` runs `review_checked_cases 2>/dev/null || true`, hiding an awk failure behind misleading 'not referenced' lines.

**Suggested work:** drop `2>/dev/null || true`, or report a missing testcases.md explicitly before the loop.

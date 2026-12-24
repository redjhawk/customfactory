# Blocking review findings about the tests (round 2)

## R2-01 [standards] `core/bin/supervisor.mjs:620`

Both blocking fixes of round 1 (skip before wait in `closePlan`; `>=` in `closedAfter`) came without a test: tests/supervisor.test.mjs has no `closePlan` case with `release.waiting` true and a covering marker with `closedAfter` true (expect `skip`), and the fake gh still puts the close 1 s after the comment, so the same-second case is not covered. AGENTS.md / factory workflow is tests first: add the two cases (a unit test for the order, and an integration test with the close event at the same `created_at` as the comment). The tests file is locked after the tests stage, so this may need to go through the pipeline's follow-up.

Triage: Confirmed. The round-1 fixes are in the code (`closePlan` checks skip before wait at core/bin/supervisor.mjs:619-620; `closedAfter` uses `>=` at line 948), but no test covers either. tests/supervisor.test.mjs:1293-1298 only calls `closePlan` with `{ tag }`, never with `waiting: true`. The fake gh in tests/supervisor-request-closing.test.sh:48-51 adds `.clock += 1` per write, so the close always comes a second after the comment. In production they usually share the second. So TC-018 (FR-REQCLOSE-010) passes even with the old buggy code and does not prove its case. Both bugs could come back without any test failing.


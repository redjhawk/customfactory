# Blocking review findings about the tests (round 1)

## R1-02 [spec] `tests/progress-comment.test.sh:700`

TC-011: "`⏸ <stage>` with nothing after the stage name for the others" (verify again is one of them). The verify-again case only asserts that no 🔄 and no ❌ line remain and that a stop comment exists. It passes with the current implementation, which shows `✅ verify` and no ⏸ line (see the finding on factory.sh:813). Suggested fix: use `stop_case 127 verify '⏸ verify' verify`, or assert `line_is "$B" verify '⏸ verify' 1`, as the other stop rows do.

Triage: Confirmed: the verify-again case (tests/progress-comment.test.sh:698-701) checks only for no 🔄, no ❌ and a stop comment, so it passes while the line reads ✅ verify. TC-011 requires `⏸ verify`; the case does not prove it.


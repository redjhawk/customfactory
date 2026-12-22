# Blocking findings about the tests

Raised by the owner after the checks of PR #194.

## `tests/test-issues.test.sh` takes 33 minutes and makes every check of the factory time out

**Problem:** in the CI of PR #194 (`test` job, 2026-12-22), `tests/test-issues.test.sh` ran from 19:46:28 to 20:19:41, 33 minutes, while every other test file together took about 10. The whole suite went from ~12 to ~45 minutes. The cause is in the file itself: `suite` (around line 299) runs the copy's whole `tests/run.sh` nested, three times: with the planted `tests/zz-tmp.test.sh` (TC-021), in order and reversed (TC-009, TC-010).

**Why it blocks:** the merge stage waits at most `FACTORY_CHECKS_TIMEOUT` (30 minutes) for the checks of a pull request, so every later pull request of the factory would stop at `merge` with "checks still running" (PR #194 itself did); and the `red` and `green` gates run the whole suite, so every factory run gets slower (two runs of #127 already hit the 4-hour job limit).

**Expected:** `tests/test-issues.test.sh` takes about as long as the other test files (a couple of minutes), so the whole suite stays near its former ~12 minutes in CI, and it keeps proving what TC-009, TC-010 and TC-021 prove. For example: prove that a hand-picked issue fails the suite on a minimal copy with only the guard and the planted file (not the whole suite); prove that the test files that shared an issue pass in both orders by running only those files (`mini_suite` already does this for a few files), not every file; and run the whole suite at most once, if at all. Do not weaken what the cases check.

# Issue #242 [#179 › #180] Validate and bound FACTORY_LOG_ATTEMPTS and FACTORY_LOG_PAUSE

**Problem**: `retry_attempts` (core/bin/lib.sh:453) takes `FACTORY_LOG_ATTEMPTS` and `FACTORY_LOG_PAUSE` from the environment unchecked. With a non-integer value, `[ "$RETRY_ATTEMPT" -lt "$attempts" ]` fails, so no fetch is tried and the stop comment says 'the log was empty'. With large values the pauses go over the five-minute bound of FR-CHECKS-016 (e.g. PAUSE=60 gives 420 s).

**Suggested work**: treat a non-integer as the default. Stop pausing once the total pauses would pass 300 s. Decide with the owner whether fewer than 3 attempts stays allowed (the technical specification mentions ATTEMPTS=1). Add a test for invalid and large values, and update changelog.d/180.md or its successor and the WORKFLOW row to match.

**If left as is:** A project that sets FACTORY_LOG_ATTEMPTS or FACTORY_LOG_PAUSE to a non-integer never fetches failed checks' logs and gets a stop comment saying 'the log was empty'. Large values make one run wait far beyond the five minutes of FR-CHECKS-016.

Part of #180. From review finding R1-01 on #241 (`docs/changes/2026-12-26-2314-issue-180-179-retry-the-download-of-a-failed-chec/followups.md`).

## Comments by trusted authors

### redjhawk at 2026-12-27T22:05:17Z

1. **a**: allow 1 and 2 (a project may opt out of retries on purpose); treat 0 and negative values as invalid, so they fall back to the default 4. FR-CHECKS-015 then applies to the default only.
2. **b**: shorten that pause to what is left of the 300 s, make that attempt, then stop pausing and trying once the budget is used up.


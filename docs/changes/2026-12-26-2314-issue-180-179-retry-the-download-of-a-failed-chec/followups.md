# Follow-ups of #180

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Validate and bound FACTORY_LOG_ATTEMPTS and FACTORY_LOG_PAUSE

Issue: https://github.com/redjhawk/customfactory/issues/242

**Problem**: `retry_attempts` (core/bin/lib.sh:453) takes `FACTORY_LOG_ATTEMPTS` and `FACTORY_LOG_PAUSE` from the environment unchecked. With a non-integer value, `[ "$RETRY_ATTEMPT" -lt "$attempts" ]` fails, so no fetch is tried and the stop comment says 'the log was empty'. With large values the pauses go over the five-minute bound of FR-CHECKS-016 (e.g. PAUSE=60 gives 420 s).

**Suggested work**: treat a non-integer as the default. Stop pausing once the total pauses would pass 300 s. Decide with the owner whether fewer than 3 attempts stays allowed (the technical specification mentions ATTEMPTS=1). Add a test for invalid and large values, and update changelog.d/180.md or its successor and the WORKFLOW row to match.

**If left as is:** A project that sets FACTORY_LOG_ATTEMPTS or FACTORY_LOG_PAUSE to a non-integer never fetches failed checks' logs and gets a stop comment saying 'the log was empty'. Large values make one run wait far beyond the five minutes of FR-CHECKS-016.

## R1-02 Possible simplification: pass the attempt number to the callback as an argument instead of

Possible simplification: pass the attempt number to the callback as an argument instead of the global `RETRY_ATTEMPT` (core/bin/lib.sh:454, read in core/bin/factory.sh:1201 `fetch_check_log`).

## R1-03 Factor the error-file path `${file%.log}.err` (core/bin/factory.sh:1190 in `fetch_check_lo

Factor the error-file path `${file%.log}.err` (core/bin/factory.sh:1190 in `fetch_check_log`, :1291 in `checks_unreadable_stop`) into a small helper, e.g. `check_err_file <log file>`.

## R1-04 In `checks_unreadable_stop` (core/bin/factory.sh:1289-1292), consider naming the `-` senti

In `checks_unreadable_stop` (core/bin/factory.sh:1289-1292), consider naming the `-` sentinel for 'no fetch attempted'. Also consider a distinct wording (e.g. 'gh gave no error text') when `fetch_check_log` fails with empty stderr and stdout, so it is not reported as 'the log was empty' (core/bin/factory.sh:1196-1197).

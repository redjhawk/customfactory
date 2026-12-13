# Follow-ups of #79

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** `pr_checks` maps `bucket == "skipping" and state == "CANCELLED"` to `cancel` (c

**Problem:** `pr_checks` maps `bucket == "skipping" and state == "CANCELLED"` to `cancel` (core/bin/factory.sh:1023), a combination gh never produces; TC-003's corner case (tests/checks.test.sh:179) feeds that combination.

**Suggested work:** drop the dead mapping, and give TC-003's corner case a realistic fixture: a SKIPPED check and a CANCELLED check of the same run, asserting one re-run of that run. Optionally note in the functional definition that a skipped check is re-run through its cancelled sibling's workflow run.

## R1-03 Problem:** checks_gate (core/bin/factory.sh:1163) mixes the post-limit re-run, several sto

**Problem:** checks_gate (core/bin/factory.sh:1163) mixes the post-limit re-run, several stop paths and three clear_limit_stops calls.

**Suggested work:** clear the limit counter in one place (when the limit branch is not taken) and move the 'cancelled again' stop into a helper like checks_unreadable_stop, so checks_gate reads as a dispatch on record kinds.

## R1-04 Problem:** clear_limit_stops is defined after checks_gate and has no comment (core/bin/fac

**Problem:** clear_limit_stops is defined after checks_gate and has no comment (core/bin/factory.sh:1193).

**Suggested work:** move it above checks_gate with a one-line comment like its neighbours.

## R1-05 Problem:** check_record leaves `$LOG_DIR/checks/<job>.log.raw` next to each cleaned log (c

**Problem:** check_record leaves `$LOG_DIR/checks/<job>.log.raw` next to each cleaned log (core/bin/factory.sh:1041).

**Suggested work:** pipe `gh api` straight into the cleanup and keep its status with PIPESTATUS, or remove the raw file after the cleanup.

## R2-02 Problem:** rerun_checks repeats 'Re-run it (or fix the cause), then answer here; the next

**Problem:** rerun_checks repeats 'Re-run it (or fix the cause), then answer here; the next run reads the checks again.' in two stop messages (core/bin/factory.sh:1080-1088).

**Suggested work:** hold the sentence in a local variable, or build one message with the reason as a variable.

## R4-02 Problem:** `rerun_checks` reads the record's third field into `file` and never uses it (co

**Problem:** `rerun_checks` reads the record's third field into `file` and never uses it (core/bin/factory.sh:1101-1103).

**Suggested work:** read that field into `_` and remove `file` from the `local` list. The repeated stop sentence is covered by R2-02.

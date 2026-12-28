# Follow-ups of #235

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-04 Problem:** `tests/changelog-checks.test.sh` extracts the four FR-CLCHECK-012 places of tec

**Problem:** `tests/changelog-checks.test.sh` extracts the four FR-CLCHECK-012 places of technical.md twice: in `cases217` (lines 460-463) and in #235 TC-006 (lines 598-601).

**Suggested work:** add one helper, such as `places <technical.md>`, that sets or prints `tier_row`, `doc_section`, `files_rows` and `ts_rows`, and call it from both blocks.

## R1-05 Problem:** `tests/changelog-checks.test.sh:501-503` works out whether `cases217` failed by

**Problem:** `tests/changelog-checks.test.sh:501-503` works out whether `cases217` failed by diffing the global `FAILS` counter, and #235 TC-008 (line 631) asserts on that diff.

**Suggested work:** have `cases217` return a non-zero status when one of its cases fails, and test that status instead of the global counter.

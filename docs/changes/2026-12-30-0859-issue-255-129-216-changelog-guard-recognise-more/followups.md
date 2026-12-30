# Follow-ups of #255

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem.** Several `expect` labels in `tests/changelog-checks.test.sh` (around line 1308)

**Problem.** Several `expect` labels in `tests/changelog-checks.test.sh` (around line 1308) reuse one TC ID for distinct variants (TC-037, TC-038, TC-039, TC-045, TC-047), so a failure line does not name the exact variant.

**Suggested work.** Suffix the variant labels (TC-038a, TC-038b, ...) or add a short variant description to each label.

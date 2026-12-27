# Test problem: `tests/test-issues.test.sh` pins the check counts that the #242 tests changed

The TDD red commit (38b3ce3) added checks to two locked files of this change, but `tests/test-issues.test.sh`
(TC-010, lines 368-372) still expects the counts measured on main before it:

- `tests/e2e.test.sh`: expected `134 passed, 0 failed`; with the #242 tests it makes **142** checks, all passing.
- `tests/checks.test.sh`: expected `213 passed, 0 failed` (twice, before and after e2e); with the #242 tests it makes
  **266** checks, all passing.

With the implementation in place, every other test passes: `retry-attempts` (85), `checks` (266), `e2e` (142), and
`docs-retry` (25) all pass, and so does the rest of `tests/run.sh` and `node --test`. Only these three TC-010 checks fail:

```
FAIL TC-010 tests/e2e.test.sh, after checks, makes its 134 checks and all pass
FAIL TC-010 tests/checks.test.sh, before e2e, makes its 213 checks and all pass
FAIL TC-010 tests/checks.test.sh, after e2e, makes its 213 checks and all pass
```

No code change can fix this, and the developer stage cannot edit a test file. Fix for the tests stage: in
`tests/test-issues.test.sh`, change 134 to 142 and 213 to 266 (lines 370-372), and update the comment on lines 368-369
to say that #242 added 8 checks to `tests/e2e.test.sh` (TC-127) and 53 to `tests/checks.test.sh` (TC-105 to TC-107,
TC-116 to TC-119, TC-122 to TC-126).

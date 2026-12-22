# Locked test problem: `tests/run.sh` was reset to its pre-change version and locked

`tests/run.sh` is locked (`FACTORY_LOCKED_EXTRA=("tests/run.sh")` in `.factory/config.sh`), and `tests.lock` records hash `789de7a1…`. The TDD red commit 3e3daad holds that version. The commit reverted every line that the first red commit (979a43d) had added to `tests/run.sh` for this change:

- the shared `FACTORY_TEST_ISSUES` directory, exported for every test file (FR-TESTISSUE-002: fresh issues are unique across the whole suite run, not only within one file);
- `bash tests/hand-picked-issues.sh` as a step of the suite (FR-TESTISSUE-007, TC-021: "the guard is part of the whole suite, not only runnable alone");
- `FACTORY_TESTS_REVERSE=1` (TC-009 reversed run, TC-010 "reversed, progress-comment runs before e2e");
- `FACTORY_TESTS_NESTED=1` and `tests/test-issues.test.sh` in the list of test files (the tests of this change never run in the suite without it).

The red commit's diff shows the cause: the tests stage reset the code of the earlier implementation (fde1335). That reset also reverted `tests/run.sh`, but `tests/run.sh` is a locked test-runner file, not implementation code.

With the locked `tests/run.sh`, the locked `tests/test-issues.test.sh` fails in these checks, whatever the implementation does:

- `TC-021 tests/run.sh fails when a test file picks its fake issue by hand` and `TC-021 its output names tests/zz-tmp.test.sh and line 3`: the suite never runs the guard, so it passes and names nothing.
- `TC-009 the reversed run runs the test files in the other order` and `TC-010 reversed, progress-comment runs before e2e`: the runner ignores `FACTORY_TESTS_REVERSE`.

The suite never runs `tests/test-issues.test.sh` either, so the green gate would pass without running any test of this change.

The fix belongs to the tests stage: put back the `tests/run.sh` lines of 979a43d (`git show 979a43d -- tests/run.sh`), relock `tests/run.sh` with that content, and keep the other locked files as they are.

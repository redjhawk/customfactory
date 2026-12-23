# Locked `tests/run.sh` lost the edits this change needs

`tests/run.sh` is locked (`FACTORY_LOCKED_EXTRA`, `tests.lock` hash `b2fe0944…`). The TDD red commit of round 3 (7b221e3) reverted it to `main`: `git diff origin/main -- tests/run.sh` is empty. It removed the two edits made by the earlier tests round (b3f1dad), which the technical specification requires ("The suite runner: `tests/run.sh` (edit)", "Files to change: `tests/run.sh`: variable, guard step"):

```bash
# The fresh fake issues of this run (tests/fresh-issue.sh): one directory shared by every test file, so no two get the same.
FACTORY_TEST_ISSUES=$(mktemp -d)
export FACTORY_TEST_ISSUES
trap 'rm -rf "$FACTORY_TEST_ISSUES"' EXIT
...
# A test file that writes a number as the issue of a factory run fails the suite, naming the file and line.
echo "== hand-picked issues"; bash tests/hand-picked-issues.sh || rc=1
```

Without the guard step, three locked checks of `tests/test-issues.test.sh` cannot pass, whatever the implementation does. The copies they run contain only `tests/run.sh` and planted test files, and no other path runs the guard:

- `TC-021 tests/run.sh fails when a test file picks its fake issue by hand` (line 336): the copy's `tests/run.sh` exits 0.
- `TC-021 its output names tests/zz-tmp.test.sh and line 3` (line 337).
- `TC-009 the guard step ran in it and passed` (line 351): the pass line never appears.

With the implementation in place (`tests/fresh-issue.sh`, `tests/hand-picked-issues.sh`, README, `changelog.d/128.md`), `bash tests/test-issues.test.sh` gives 68 passed and 3 failed: exactly these three.

Fix: the tests stage restores the two blocks above in `tests/run.sh` (the version locked in round 2, hash `30bfb783…`) and relocks it.

# Follow-ups of #230

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** `entry230` in `tests/changelog-checks.test.sh:622` uses `cat | grep | grep | gr

**Problem:** `entry230` in `tests/changelog-checks.test.sh:622` uses `cat | grep | grep | grep`, the pipe shape #230 removed elsewhere. It is safe because the last grep has no `-q`, but readers may copy it into a `grep -q` check.

**Suggested work:** add a one-line comment saying why it is safe, or read the files with `grep -hiF 'changelog check' -- "$@" | ...` without `cat`.

## R1-03 Problem:** `tests/changelog-checks.test.sh:617` (#230 TC-006) reads `$WORK/release-1.log`,

**Problem:** `tests/changelog-checks.test.sh:617` (#230 TC-006) reads `$WORK/release-1.log`, written by the TC-010 case at line 445, without saying so.

**Suggested work:** add a comment above line 617 saying that it reuses the whole-suite log of TC-010 (line 445) to avoid a second full run, and that it must stay after that case.

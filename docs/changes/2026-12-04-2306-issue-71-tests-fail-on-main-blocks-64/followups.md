# Follow-ups of #71

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `tests/environment.test.sh:266` breaks a copy of `tests/gates.test.sh` with a `

**Problem:** `tests/environment.test.sh:266` breaks a copy of `tests/gates.test.sh` with a `sed` tied to the exact text of its line 89 (`"Bash(npm test:*) "$`). If that line is reworded, the sed does nothing and TC-014 fails with a misleading message.

**Suggested work:** after the sed, check that the copy really differs (`cmp -s`) and fail with a clear message if it does not. Or inject the failure through a stub test file in `$COPY/tests` that prints `  FAIL <name>` and exits 1. Keep TC-014's intent: a real failure is named and the exit status is non-zero.

## R1-02 Problem:** `tests/environment.test.sh:148-200` repeats the eval subshell setup three times

**Problem:** `tests/environment.test.sh:148-200` repeats the eval subshell setup three times (mkdir, cd, FACTORY_HOME unset/export, EVAL_RUN_DIR, source `evals/lib.sh`).

**Suggested work:** extract one helper `in_eval_dir <dir> <home> <action...>` and use it in `eval_fixture`, `eval_repair` and the `pipeline_home` block.

## R1-03 Problem:** `suite()` and `one()` in `tests/environment.test.sh:39-49` repeat the same env,

**Problem:** `suite()` and `one()` in `tests/environment.test.sh:39-49` repeat the same env, redirect and rc lines.

**Suggested work:** make `suite` call a shared `run_under <name> <cmd...>` helper, or make it a thin wrapper over `one`.

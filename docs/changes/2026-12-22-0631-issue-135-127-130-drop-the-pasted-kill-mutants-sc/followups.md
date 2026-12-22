# Follow-ups of #135

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** the `#135 TC-002` checks in `tests/testing-rules.test.sh:306-315` grep the file

**Problem:** the `#135 TC-002` checks in `tests/testing-rules.test.sh:306-315` grep the file's own source. They need split strings (`"KILL_""MUTANTS"`, `[c]mp`) so they do not match themselves, and they depend on the current wording. The lasting property is already checked by running the scenario (TC-008 `--setup-only`, `#135 TC-003`).

**Suggested work:** next time this file is edited, drop the self-grep checks, or keep only the `grep -c` count of TC-008 checks, and update TC-002 in the test cases to match.

## R1-02 Problem:** `#135 TC-003` (`tests/testing-rules.test.sh:374-395`) copies the factory and ru

**Problem:** `#135 TC-003` (`tests/testing-rules.test.sh:374-395`) copies the factory and runs this whole test file again in the copy. A `TESTRULES_NESTED` environment flag keeps the nested run from repeating the section, which is hidden control flow and doubles the file's run time.

**Suggested work:** run only `$C/evals/run.sh --setup-only skill-testing-rules-kill-mutants` against the edited copy. That checks the same property with no recursion guard. Update TC-003 in the test cases to match.

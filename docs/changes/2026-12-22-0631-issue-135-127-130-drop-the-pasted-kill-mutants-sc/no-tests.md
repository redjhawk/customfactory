# No red phase: the whole change is an edit of a test file

Issue #135 asks to remove the pasted `KILL_MUTANTS` copy of `evals/scenarios/skill-testing-rules-kill-mutants/scenario.sh` and its byte-for-byte `cmp` check from `tests/testing-rules.test.sh`, keeping the `--setup-only` TC-008 check. That file matches the locked test-file pattern (`^tests/.*\.test\.(sh|mjs)$`), so only this stage can edit it; the developer cannot. No production code changes, so no test can fail before an "implementation": the edit itself is the change, and the `gate_red` run of attempt 1 correctly found every test passing.

This stage made the edit in `tests/testing-rules.test.sh`:

- removed the `KILL_MUTANTS` heredoc and the `TC-008 the kill-mutants scenario is unchanged` `cmp` check;
- kept `TC-008 the kill-mutants scenario still builds with the updated skill` (`evals/run.sh --setup-only`);
- added regression checks named after the test cases:
  - `#135 TC-001`: `--setup-only` fails for a scenario that does not exist, so it never passes vacuously;
  - `#135 TC-002`: the file has no pasted copy, no `cmp` against the scenario, no "unchanged" check, and exactly one TC-008 check;
  - `#135 TC-003`: in a git copy of the factory where the scenario has gained only a comment and blank lines, the file passes with no failing check; an edit that breaks `setup` fails the setup-only check.

`bash tests/testing-rules.test.sh`: 45 passed, 0 failed. These checks stay as regression checks next to this file.

# Issue #135 [#127 › #130] Drop the pasted kill-mutants scenario copy from tests/testing-rules.test.sh

**Problem:** `tests/testing-rules.test.sh:223-255` (KILL_MUTANTS + TC-008 `cmp`) pastes the whole kill-mutants scenario and compares it byte for byte. That freezes the scenario for every future change.

**Suggested work:** remove the pasted copy and the `cmp` test. Keep the `--setup-only` TC-008 check, which asserts the property that lasts (the scenario still builds with the updated skill).

**If left as is:** The next change that edits evals/scenarios/skill-testing-rules-kill-mutants/scenario.sh fails tests/testing-rules.test.sh for no behavioural reason. That change then also has to edit an unrelated test file, which is locked for its developer.

Part of #130. From review finding R1-03 on #134 (`docs/changes/2026-12-12-1416-issue-130-127-teach-test-authors-to-keep-tests-in/followups.md`).

## Comments by trusted authors


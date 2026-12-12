# Follow-ups of #130

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-03 Drop the pasted kill-mutants scenario copy from tests/testing-rules.test.sh

Issue: https://github.com/redjhawk/customfactory/issues/135

**Problem:** `tests/testing-rules.test.sh:223-255` (KILL_MUTANTS + TC-008 `cmp`) pastes the whole kill-mutants scenario and compares it byte for byte. That freezes the scenario for every future change.

**Suggested work:** remove the pasted copy and the `cmp` test. Keep the `--setup-only` TC-008 check, which asserts the property that lasts (the scenario still builds with the updated skill).

**If left as is:** The next change that edits evals/scenarios/skill-testing-rules-kill-mutants/scenario.sh fails tests/testing-rules.test.sh for no behavioural reason. That change then also has to edit an unrelated test file, which is locked for its developer.

## R1-05 Problem:** `tests/testing-rules.test.sh:41-48` picks each new rule by a chain of keyword g

**Problem:** `tests/testing-rules.test.sh:41-48` picks each new rule by a chain of keyword greps (own, fixtures, another test, order; changelog, history, version, latest, first, topmost, never). A reasonable rewording of the skill breaks TC-001/TC-002/TC-010/TC-011 without any change in behaviour.

**Suggested work:** match each rule on one or two distinctive terms instead (for example `another test` for the independence rule and `topmost|latest` together with `changelog|history` for the entry rule).

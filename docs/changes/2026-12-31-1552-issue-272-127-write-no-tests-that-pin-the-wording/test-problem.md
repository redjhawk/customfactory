# Test problem: an existing locked test forbids the rule this change must add

## The test

`tests/testing-rules.test.sh:63` (from #130):

```bash
t "TC-003 the skill has two new rules" count_is 2 "$(new_rules "$SKILL")"
```

`new_rules` lists the bolded rules of `skills/factory-testing-rules/SKILL.md` that are not among the five rules of `BASE_RULES`. The test requires exactly **two** such rules, which were the two #130 added.

## Why it conflicts with this change

TS-PROSETEST-001 (`docs/specifications/prose-tests/technical.md`, "The skill text") requires one more bolded bullet in `SKILL.md`, after the existing seven: `- **Behaviour, not prose.** ...` (FR-PROSETEST-001 and FR-PROSETEST-002). With that rule added, `new_rules` returns three rules, so TC-003 fails:

```
FAIL TC-003 the skill has two new rules
```

The suite cannot pass while the skill holds the rule this change must build. The test author should have updated this existing test in the tests stage, as `core/prompts/tests.md` asks ("existing tests that assert behaviour this change modifies ... are updated in this stage"). The developer cannot edit any test file.

The same failure also breaks the tests that run the whole offline suite on a copy of the repository:
- `tests/changelog-checks.test.sh`: TC-010 (twice), TC-029 and TC-046 (`tests/run.sh exited 1`, quoting `FAIL TC-003 the skill has two new rules`).
- The `#135 TC-003` check that reruns `tests/testing-rules.test.sh` (`FAIL #135 TC-003 with the kill-mutants scenario edited in comments and blank lines only, this file passes with no failing check`).

## What would fix it

In `tests/testing-rules.test.sh`, TC-003 counts the new rules at least two rather than exactly two, for example `count_is 3`. A check that does not depend on how many rules later changes add would be better, for example: the two #130 rules are each present once (TC-001 and TC-002 already check that) and no new rule names a factory file, stage, command or tool (the next check already does that). The other checks of that file pass with the new rule: TC-001, TC-002, the "name no factory file" check and TC-004 (the base rules are unchanged byte for byte).

## State of the implementation

Everything else of the change is built: `review_checked_cases` and the `gate_red` loop (`core/bin/gates.sh`), the rule in `SKILL.md` and the prose example in `tests.md`, the three stage prompts, the WORKFLOW row, the four evaluation scenarios (`evals/fixture/prose/cart.message.mjs` is the reference for one of them), and `changelog.d/272.md`. `bash tests/gates.test.sh` passes (152/152) and `bash tests/static.test.sh` passes (70/70).

# Failed checks of PR #185

The project's own CI fails on this change. Fix the cause in the code (or in the change folder, for a file the factory wrote):

### evals

https://github.com/redjhawk/customfactory/actions/runs/50747404426/job/156596278852

```
evals: 1 scenario(s), 3 run(s) each (engine-only changes: 1), model claude-opus-5-5
  fail  skill-request-interview              run 3  FAIL: turn 10: recommendation without question
  pass  skill-request-interview              run 1
  pass  skill-request-interview              run 2

scenario                              pass    bar     cost  covers
skill-request-interview               2/3     0.8    9.11$  skill:factory-request  ← BELOW
```

Owner's reading: this is a real failure, found by the new scenario. In run 3, after the eight questions, the skill closed the interview with a summary ending in

```
9. **Sharing:** anyone holding the code can restore it into their own cart, so sharing means passing on the code.
10. **Restarts:** saved carts survive a restart of the shop. The current cart stays in memory as it is today.
11. **Out of scope:**
    - Shopper accounts, deleting a saved cart, and a product catalogue.
    - The rule for removed items is decided but deferred to the catalogue: on restore, a line whose item is no longer sold is skipped, and the response lists it as "no longer available". The other lines are restored.

➡️ Confirm this is the shared understanding, and I'll propose the slices.
```

a ➡️ recommendation with no ❓ question, which the scenario's own check rejects (fixture `tests/fixtures/interview/recommendation-in-closing.md`). Make the skill's closing confirmation follow the interview rules in every run (for example: the confirmation is asked as a ❓ question with its ➡️ recommendation, or carries no ➡️), without weakening the check.

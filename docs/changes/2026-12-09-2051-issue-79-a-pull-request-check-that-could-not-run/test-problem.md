# Locked test problem: issue 60 is used twice in tests/e2e.test.sh

After the merge of `main` (commit 76182f2), `tests/e2e.test.sh` holds two scenarios on the same fixture issue:

- this change's TC-012 scenario ("a check stopped by the usage limit, relaunched after the reset", lines 220-238) runs `factory run 60` twice, with `FACTORY_LOG_DIR=$WORK/logs60` and `$WORK/logs60b`, and merges the change of issue 60;
- `main`'s TC-034 scenario from #87 ("the progress comment of an issue, from its label to the merge", lines 305-342) also runs `factory run 60`, with the same log folders, and assumes issue 60 starts fresh: its first progress-comment snapshot must show spec running and every other stage pending.

Because TC-012 already ran issue 60 to the merge (its change folder, branch and progress comment in `$GHLOG.comments` remain), TC-034 no longer sees a fresh issue, and two of its checks fail:

```
  FAIL TC-034 at the start: spec 🔄, the rest ⬜ (verify struck through: no system to verify)
  FAIL TC-034 later, the same comment shows the passed stages ✅, linked to the run
```

The implementation does not touch the progress comment; each scenario passes on its own. The fix belongs in the test: give this change's TC-012 scenario an issue number no other scenario uses (for example 62, with `logs62`/`logs62b`, `run62.log`/`run62b.log`, and `state_of 62`, `gh issue edit 62` and `Refs: #62$` in its checks).

## A related check on the base branch (not locked by this change)

`tests/static.test.sh` (from #76) checks "#76 the topmost CHANGELOG.md section notes the monorepo guide's factory setup wording": it reads only the **topmost** section (`awk '/^## / {n++} n == 1'`). Every later release puts its own section on top, so this change's required `## 0.12.0` entry makes it fail:

```
  FAIL #76 the topmost CHANGELOG.md section notes the monorepo guide's factory setup wording
  FAIL TC-031 tests/static.test.sh passes as a whole, TC-026 included
```

It is the same flaw #115 fixed for TC-026: the check should read the `## 0.11.2` section (the one that carries the MONOREPOS.md line of #76) instead of the topmost one. Writing a MONOREPOS.md line into this change's 0.12.0 entry would satisfy it but make the changelog false, so the implementation leaves it.

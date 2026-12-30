# Locked test contradicts the green gate: TC-055 forbids `changelog.d/256.md`

`tests/changelog-checks.test.sh:1101` (TC-055) fails when `changelog.d/256.md` exists ("the change of #256 leaves no fragment"). The `green` gate fails when it is missing:

```
changelog.d/256.md is missing: every change leaves its changelog fragment (format: changelog.d/README.md)
```

Attempt 1 left no fragment and failed the gate. Attempt 2 added a `Step: patch` fragment, and TC-055 failed:

```
FAIL TC-055 the change of #256 edits only tests/changelog-checks.test.sh and docs/ (not tests/changelog-guard.sh) and adds no changelog.d/256.md
     changelog.d/256.md exists: the change of #256 leaves no fragment
```

No implementation satisfies both. This repository's rule for the developer stage is that every change adds `changelog.d/<issue>.md`, and a tests-only change uses `Step: patch`. So the "no fragment" part of the test is wrong, and so is the matching text in the specifications.

Fix needed (tests stage and specifications):
- TC-055: keep the check that the diff touches only `tests/changelog-checks.test.sh` and `docs/`, with `tests/changelog-guard.sh` unchanged. Also allow `changelog.d/256.md`, or require it with `Step: patch` and a passing `tools/release.sh check`. Drop the "no `changelog.d/256.md`" assertion, in both branches (lines 1101 and 1103).
- `docs/specifications/changelog-checks/functional.md` FR-CLCHECK-019, `technical.md` (TC-055 row, the "No `changelog.d/256.md`" line, TS-CLCHECK-016), `testcases.md` TC-055 and `no-tests.md`: replace "no fragment" with "a `Step: patch` fragment".

All other tests pass (TC-050 to TC-054 included). The fragment from this attempt is listed in `delete.txt`, so the tree stays as the tests stage left it.

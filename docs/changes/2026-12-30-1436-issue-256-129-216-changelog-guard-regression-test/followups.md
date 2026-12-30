# Follow-ups of #256

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 changelog-checks spec: FR-CLCHECK-019 and TC-055 still say #256 leaves no fragment

Issue: https://github.com/redjhawk/customfactory/issues/270

**Problem.** `docs/specifications/changelog-checks/functional.md:84` (FR-CLCHECK-019) and `:103` (acceptance criterion), `technical.md:231`, `:237` ('No `changelog.d/256.md`'), `:242` (TS-CLCHECK-016 'no fragment') and TC-055 in `docs/changes/2026-12-30-1436-issue-256-129-216-changelog-guard-regression-test/testcases.md` say the #256 change adds no `changelog.d/` fragment. The change ships `changelog.d/256.md` (`Step: patch`), as the green gate requires, and TC-055 in `tests/changelog-checks.test.sh` pins that.

**Suggested work.** Reword these places to say that the change leaves a `Step: patch` fragment `changelog.d/256.md` and that the fragment is its only file outside `tests/changelog-checks.test.sh` and `docs/`. Also record that TC-055 selects the change's files by the commits whose message names #256, so that it does not fail on other branches (see R1-02).

**If left as is:** The merged changelog-checks specification will keep a requirement (no fragment for a tests-only change) that the green gate makes impossible. A later stage agent that follows FR-CLCHECK-019 or TC-055 as written will write a test or a change that the gate refuses, which costs another round trip as #256 did.

## R1-02 TC-055 (`tests/changelog-checks.test.sh:1102-1110`) selects the change's files by grepping

TC-055 (`tests/changelog-checks.test.sh:1102-1110`) selects the change's files by grepping commit messages for `#256`. This differs from technical.md:231 (`git diff --name-only main...HEAD`) on purpose, because a branch-wide diff would fail on every later branch. Record the reason in testcases.md and technical.md together with the R1-01 documentation fix.

## R1-03 TC-052 (`tests/changelog-checks.test.sh:1062-1070`) repeats TC-050/TC-051 on a determinist

TC-052 (`tests/changelog-checks.test.sh:1062-1070`) repeats TC-050/TC-051 on a deterministic guard. Consider dropping it, or folding the repeat into TC-050/051, the next time this block is touched.

## R1-04 The TC-052 loop (`tests/changelog-checks.test.sh:1063-1067`) packs `dir:file:line` into on

The TC-052 loop (`tests/changelog-checks.test.sh:1063-1067`) packs `dir:file:line` into one string. If the loop is kept, use two variables or a helper (or remove it, see R1-03).

## R1-05 `tests/changelog-checks.test.sh:1085` and `:1092` both use the ID TC-054. Consider TC-054a

`tests/changelog-checks.test.sh:1085` and `:1092` both use the ID TC-054. Consider TC-054a/b, or keep only the no-argument call.

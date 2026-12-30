# Issue #270 [#216 › #256] changelog-checks spec: FR-CLCHECK-019 and TC-055 still say #256 leaves no fragment

**Problem.** `docs/specifications/changelog-checks/functional.md:84` (FR-CLCHECK-019) and `:103` (acceptance criterion), `technical.md:231`, `:237` ('No `changelog.d/256.md`'), `:242` (TS-CLCHECK-016 'no fragment') and TC-055 in `docs/changes/2026-12-30-1436-issue-256-129-216-changelog-guard-regression-test/testcases.md` say the #256 change adds no `changelog.d/` fragment. The change ships `changelog.d/256.md` (`Step: patch`), as the green gate requires, and TC-055 in `tests/changelog-checks.test.sh` pins that.

**Suggested work.** Reword these places to say that the change leaves a `Step: patch` fragment `changelog.d/256.md` and that the fragment is its only file outside `tests/changelog-checks.test.sh` and `docs/`. Also record that TC-055 selects the change's files by the commits whose message names #256, so that it does not fail on other branches (see R1-02).

**If left as is:** The merged changelog-checks specification will keep a requirement (no fragment for a tests-only change) that the green gate makes impossible. A later stage agent that follows FR-CLCHECK-019 or TC-055 as written will write a test or a change that the gate refuses, which costs another round trip as #256 did.

Part of #256. From review finding R1-01 on #269 (`docs/changes/2026-12-30-1436-issue-256-129-216-changelog-guard-regression-test/followups.md`).

## Comments by trusted authors


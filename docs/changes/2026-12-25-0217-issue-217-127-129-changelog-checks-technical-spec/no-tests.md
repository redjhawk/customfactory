# No new behaviour to test (#217)

The whole change is an edit of the specification documents under `docs/specifications/changelog-checks/`, and the specification stages already made it:

- `f30997f` (functional specification): FR-CLCHECK-008 reworded to the `changelog.d/129.md` fragment, FR-CLCHECK-009 added, scope and acceptance criteria updated in `functional.md`.
- `4d5b66d` (technical specification): `technical.md` names `changelog.d/129.md` in the Documentation tier row, the Documentation section, the Files to change table and TS-CLCHECK-005; the `## 1.3.2` section and the `core/VERSION` bump are gone; TS-CLCHECK-006 added.

`git diff main` holds every edit the issue asks for; no code changes. The cases TC-001 to TC-007 of `testcases.md` are kept as regression checks in `tests/changelog-checks.test.sh` (named `TC-00n (#217) …`); they pass on this branch, and TC-004 to TC-006 fail on the `technical.md` of `main`.

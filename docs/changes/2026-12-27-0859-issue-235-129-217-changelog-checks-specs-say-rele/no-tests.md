# No red tests: the specification stages already made the change

Issue #235 asks only for edits of `docs/specifications/changelog-checks/functional.md` and `technical.md`. The earlier stages of this change made all of them:

- `ddbe624` (functional specification): FR-CLCHECK-008 reworded (release v1.5.0 consumed the fragment, not recreated), its acceptance criterion reworded as the issue suggests, new FR-CLCHECK-013 and its acceptance criterion.
- `597ebb2` (technical specification): the Documentation section's sentence that v1.5.0 consumed `changelog.d/129.md` and that `bash tools/release.sh check changelog.d/129.md` runs only while the fragment exists; the #217 table row `TC-001, TC-003` reworded the same way; no `1.3.2`.

The cases TC-001 to TC-009 of `testcases.md` are in `tests/changelog-checks.test.sh` (named `#235 TC-nnn …`) as regression checks, and they pass already. TC-002 also runs on fixture copies with each pre-change line restored and fails on them, so it is not vacuous.

This stage also updated two existing #217 cases of the same file, which the reworded specifications made fail:

- TC-006 (#217) now also accepts `consumed` on a line that names `CHANGELOG.md`, because the new Documentation sentence names `CHANGELOG.md` as where the release put the entry, not as work of the change.
- TC-007 (#217) now also accepts `untouched` on a line that names `core/VERSION` (the TS-CLCHECK-010 row).

The #217 block became the function `cases217 <root>`, so TC-008 can run it again on copies with the fragment gone and recreated. Nothing is left for the implementation stage.

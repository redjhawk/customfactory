# Locked tests TC-001 and TC-003 (#217) need a fragment the daily release already consumed

`tests/changelog-checks.test.sh` lines 409-444 require `changelog.d/129.md` to exist:

- TC-001 (line 414): fails with `changelog.d/129.md does not exist`.
- TC-003 (lines 440-443): fails with `the step line of changelog.d/129.md is not 'Step: patch'` and `changelog.d/ holds 0 files named 129.md, not 1`.

## Why the tests are wrong now

The daily release `36ceb5d release: v1.5.0` (merged into this branch by `8d5e7b6`) did what `docs/RELEASING.md` says it does: it deleted `changelog.d/129.md` and turned it into the `## 1.5.0` entry of `CHANGELOG.md` (line 11: "Changelog checks in the factory's own tests read the section of their own version … refuse a test that reads the topmost section …"). The fragment is gone on `main` for a correct reason.

The developer cannot make these tests pass:

- Creating `changelog.d/129.md` again would make the next daily release add the #129 entry to `CHANGELOG.md` a second time, which is against `docs/RELEASING.md` and FR-CLCHECK-008.
- The test file is locked, so it cannot be fixed in this stage.

TC-002 and TC-004 to TC-007 pass; the specification edits the issue asks for are already on the branch (`4d5b66d`).

## Suggested fix

Accept a release section in place of the fragment, as TC-012 (#129) of the same file already does ("a release section of CHANGELOG.md or a fragment of changelog.d/"):

- TC-001: when `changelog.d/129.md` exists, run the current checks. Otherwise pass when a `## X.Y.Z` section of `CHANGELOG.md` (any section, found with a whole-file search so the guard stays green) holds a `- ` entry that contains both `own version` and `topmost`.
- TC-003: keep the RELEASING.md checks. Check the step line only when the fragment exists, and allow 0 or 1 files named `129.md`, never more.

Update `testcases.md` TC-001 and TC-003 the same way: "the fragment, or the release entry the daily release made from it".

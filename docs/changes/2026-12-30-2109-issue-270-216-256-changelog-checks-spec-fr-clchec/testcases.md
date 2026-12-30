# Test cases: issue #270, changelog-checks specification says #256 leaves a fragment

The change edits documents only. Every case is a whole-file search (level: unit) run against the files of the repository, written as a block in `tests/changelog-checks.test.sh`, numbered after TC-055. A search that finds no match for a forbidden phrase passes only if the file was read (the case first checks that the file exists and is non-empty).

Files: `F` = `docs/specifications/changelog-checks/functional.md`, `T` = `docs/specifications/changelog-checks/technical.md`, `Q` = `docs/changes/2026-12-30-1436-issue-256-129-216-changelog-guard-regression-test/testcases.md`.

| ID | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-056 | FR-CLCHECK-019, FR-CLCHECK-020, UC-CLCHECK-008 (3a) | unit (whole-file search) | Given `T` and `Q`. When searched for `no fragment`, ``No `changelog.d/256.md` `` and ``changelog.d/256.md` does not exist`` (case-insensitive). Then no line matches in either file. | Both files, each phrase; case variants. |
| TC-057 | FR-CLCHECK-020, UC-CLCHECK-008 (1, 2) | unit (whole-file search) | Given the TC-055 row of `Q`, the coverage row `FR-CLCHECK-019` of `Q`, the TS-CLCHECK-016 row of `T`, and the sentence after the Files to change table of #256 in `T`. When each is read. Then each contains `changelog.d/256.md` and `Step: patch`. | One check per place, naming the place in the message. |
| TC-058 | FR-CLCHECK-020, UC-CLCHECK-008 (3) | unit (whole-file search) | Given the TC-055 row of `Q` and the TS-CLCHECK-016 row of `T`. When read. Then each says the fragment is the change's only file outside `tests/changelog-checks.test.sh` and `docs/` (contains both paths and the word `only`). | Wording may vary; both paths required. |
| TC-059 | FR-CLCHECK-019, FR-CLCHECK-020, UC-CLCHECK-008 (4) | unit (whole-file search) | Given the TC-055 row of `Q` and the TS-CLCHECK-016 row of `T`. When read. Then each says that the change's files are selected by the commits whose message names `#256`. | Not "the whole diff against `main`" as the selection rule: the row must not say that TC-055 lists the diff against main. |
| TC-060 | FR-CLCHECK-019 | unit (whole-file search) | Given `F`. When FR-CLCHECK-019 and the #256 acceptance criterion are read. Then they contain `changelog.d/256.md`, `Step: patch`, the commit selection by `#256`, and not `leaves no` / `no fragment`. | Requirement line and acceptance line both checked. |
| TC-061 | FR-CLCHECK-019, UC-CLCHECK-008 (4a, 4b) | integration | Given the real `tests/changelog-checks.test.sh` TC-055 block. When `bash tests/changelog-checks.test.sh` runs on this branch (no commit naming #256, or only docs commits) and `changelog.d/256.md` exists with first line `Step: patch`. Then TC-055 reports ok and the script exits 0. | Branch without #256 commits passes; the fragment present with another first line would fail (existing test). |
| TC-062 | FR-CLCHECK-020 | unit (whole-file search) | Given the files of `changelog.d/`. When searched. Then `changelog.d/270.md` exists, first line `Step: patch`, with a `### Changes` entry in the format `docs/RELEASING.md` describes naming the changelog-checks specification and `#256`. | May instead sit in a release section of `CHANGELOG.md` after the daily release; either passes. |
| TC-063 | FR-CLCHECK-020 | integration | Given the change's commits whose message names #270. When their files are listed. Then every path is under `docs/`, or is `changelog.d/270.md`; no `tests/` or `core/` file. | Selection by commit message as in TC-055, so it passes on other branches and when no such commit exists. |
| TC-064 | FR-CLCHECK-019, FR-CLCHECK-020 | integration | Given the repository tree after the change. When `tests/run.sh` runs. Then exit 0 (all offline tests, including the guard step and the TC-055 block). | Documentation edits do not break existing spec-pinning cases. |

## Coverage

| Requirement | Cases |
|---|---|
| FR-CLCHECK-019 | TC-056, TC-059, TC-060, TC-061, TC-064 |
| FR-CLCHECK-020 | TC-056 to TC-059, TC-062, TC-063, TC-064 |
| UC-CLCHECK-008 | TC-056 to TC-059, TC-061 |

# Test cases: changelog work in the technical specification and the fragment (#217)

Scope: FR-CLCHECK-008 and FR-CLCHECK-009 (the guard and the checks of FR-CLCHECK-001 to 007 keep their cases from #129). Offline, bash; every check reads files with whole-file searches (never the topmost section of `CHANGELOG.md`, so the guard stays green). Proposed home: `tests/changelog-checks.test.sh`.

| TC | Covers | Level |
|---|---|---|
| TC-001 | FR-CLCHECK-008, UC-CLCHECK-001 | integration |
| TC-002 | FR-CLCHECK-008, UC-CLCHECK-001 | integration |
| TC-003 | FR-CLCHECK-008, UC-CLCHECK-003 | integration |
| TC-004 | FR-CLCHECK-009, UC-CLCHECK-003 | integration |
| TC-005 | FR-CLCHECK-009, UC-CLCHECK-003 | integration |
| TC-006 | FR-CLCHECK-009, FR-CLCHECK-008, UC-CLCHECK-003 | integration |
| TC-007 | FR-CLCHECK-009, UC-CLCHECK-003 | integration |

## TC-001: the fragment exists, is valid and says what the change does
- **Covers:** FR-CLCHECK-008, UC-CLCHECK-001
- **Level:** integration (real file, real `tools/release.sh check`)
- **Given** the repository
- **When** `changelog.d/129.md` is read and `bash tools/release.sh check changelog.d/129.md` runs
- **Then** the file exists, its first line is exactly `Step: patch`, it has a `### Changes` heading with at least one `- ` entry containing `own version` and `topmost`, and the check exits 0
- **Corner cases:** no `### Upgrade notes` section is required; the fragment is not empty after the heading. Once the daily release has consumed the fragment (deleted it and written its `CHANGELOG.md` entry), the case passes when a `- ` entry of a `## X.Y.Z` section of `CHANGELOG.md` (any section, whole-file search) contains `own version` and `topmost`: the fragment, or the release entry the daily release made from it.

## TC-002: the change leaves CHANGELOG.md and core/VERSION without a 1.3.2 release
- **Covers:** FR-CLCHECK-008, UC-CLCHECK-001
- **Level:** integration (git diff against the base branch `main`)
- **Given** the change's branch and `main`
- **When** the files changed between `main` and the branch are listed
- **Then** neither `CHANGELOG.md` nor `core/VERSION` is in the list
- **Corner cases:** skipped with a message when `main` is unavailable (shallow clone); a whole-file search of `CHANGELOG.md` for the heading `## 1.3.2` is not used as proof, since the daily release may add it later.

## TC-003: the fragment fits the release procedure
- **Covers:** FR-CLCHECK-008, UC-CLCHECK-003 (postconditions)
- **Level:** integration
- **Given** `docs/RELEASING.md` and `changelog.d/129.md`
- **When** `docs/RELEASING.md` is searched for `changelog.d` and the fragment's first line is read
- **Then** RELEASING.md names the fragment mechanism and the daily release as the writer of the `CHANGELOG.md` entry and the version, and the fragment's step line, while the fragment exists, is `Step: patch`
- **Corner cases:** at most one file of its name (`changelog.d/129.md` listed once, or not at all after the daily release consumed it).

## TC-004: no 1.3.2 in the technical specification
- **Covers:** FR-CLCHECK-009, UC-CLCHECK-003 (4, 3a)
- **Level:** integration
- **Given** `docs/specifications/changelog-checks/technical.md`
- **When** it is searched for the literal `1.3.2`
- **Then** there is no match (zero lines)
- **Corner cases:** `## 1.3.2` and `1.3.2 entry` forms are both covered by the plain literal search.

## TC-005: the four places name the fragment
- **Covers:** FR-CLCHECK-009, UC-CLCHECK-003 (2, 3)
- **Level:** integration
- **Given** `technical.md`
- **When** these are extracted: the `| Documentation |` row of the tier table; the lines under `### Documentation` up to the next heading; the rows of the `## Files to change` table; the row of the `TS-CLCHECK-` line whose requirement column contains `FR-CLCHECK-008`
- **Then** each of the four extracts contains `changelog.d/129.md`
- **Corner cases:** an extract that is empty fails the case (a renamed heading is not a pass); exactly one `TS-` row realises FR-CLCHECK-008.

## TC-006: the specification does not make the change edit CHANGELOG.md or core/VERSION
- **Covers:** FR-CLCHECK-009, FR-CLCHECK-008, UC-CLCHECK-003 (5, 6)
- **Level:** integration
- **Given** `technical.md`
- **When** every line that names `core/VERSION` or `CHANGELOG.md` is listed, excluding lines naming only the guard's reads (`reads CHANGELOG.md`, `names the changelog`, the guard behaviour and existing checks sections), i.e. those in the Documentation tier row, Documentation section, Files to change and FR-CLCHECK-008 row
- **Then** each such line contains `unchanged` (or `leaves`/`does not`) next to the name, and none of them has `bump`, `new section` or `entry and version` as an instruction to edit
- **Corner cases:** the Files to change table has no row whose file column is `CHANGELOG.md` or `core/VERSION` with an edit as its change; a line saying the change leaves them unchanged passes.

## TC-007: the specification and the use case agree
- **Covers:** FR-CLCHECK-009, UC-CLCHECK-003 (postconditions)
- **Level:** integration
- **Given** `technical.md`, `docs/specifications/changelog-checks/functional.md` and `docs/RELEASING.md`
- **When** each is searched for `changelog.d/129.md`
- **Then** `technical.md` and `functional.md` both name it, and none of the three tells the reader to write a `CHANGELOG.md` section or raise `core/VERSION` by hand for this change
- **Corner cases:** a reference to `core/VERSION` in RELEASING.md describing what the daily release does is allowed.

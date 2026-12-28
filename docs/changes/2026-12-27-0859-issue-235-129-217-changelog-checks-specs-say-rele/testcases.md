# Test cases: the changelog-checks specifications say release v1.5.0 consumed `changelog.d/129.md` (#235)

Scope: FR-CLCHECK-013 and FR-CLCHECK-008 (reworded), with UC-CLCHECK-005; FR-CLCHECK-012 stays proved by its #217 cases. Offline, bash, whole-file searches of `docs/specifications/changelog-checks/functional.md` and `technical.md`, `CHANGELOG.md` and `changelog.d/`. Proposed home: `tests/changelog-checks.test.sh` (new cases named `#235 TC-nnn …`). No check reads the topmost section of `CHANGELOG.md`, so the guard stays green. Specification lines are located by their literal ID or heading (`**FR-CLCHECK-008**`, `## Acceptance criteria`, `TS-CLCHECK-005`, `## Documentation fix of #217`), and an extract that is empty fails its case.

| TC | Covers | Level |
|---|---|---|
| TC-001 | FR-CLCHECK-008, FR-CLCHECK-013, UC-CLCHECK-005 | integration |
| TC-002 | FR-CLCHECK-008, FR-CLCHECK-013, UC-CLCHECK-005 | integration |
| TC-003 | FR-CLCHECK-013, UC-CLCHECK-005 | integration |
| TC-004 | FR-CLCHECK-013, UC-CLCHECK-005 | integration |
| TC-005 | FR-CLCHECK-013, UC-CLCHECK-005 | integration |
| TC-006 | FR-CLCHECK-013, FR-CLCHECK-012, UC-CLCHECK-005 | integration |
| TC-007 | FR-CLCHECK-013, FR-CLCHECK-008, UC-CLCHECK-005 | integration |
| TC-008 | FR-CLCHECK-013, FR-CLCHECK-008, UC-CLCHECK-005 | integration |
| TC-009 | FR-CLCHECK-013, FR-CLCHECK-008, UC-CLCHECK-005 | integration |

## TC-001: functional.md words FR-CLCHECK-008 and its acceptance criterion as consumed
- **Covers:** FR-CLCHECK-008, FR-CLCHECK-013, UC-CLCHECK-005 (2)
- **Level:** integration (real file)
- **Given** `functional.md`
- **When** the `- **FR-CLCHECK-008**:` line and the acceptance-criteria line that starts with `` - `changelog.d/129.md` `` are extracted
- **Then** the requirement line contains `release v1.5.0` and `not recreated`; the criterion line contains `holds the entry until the daily release turns it into a` and `(1.5.0)` and `adds no` and `core/VERSION`; neither line says the fragment exists now
- **Corner cases:** each extract is exactly one line (a duplicated or missing line fails); an empty extract fails.

## TC-002: no present-tense existence, creation request or passing command in functional.md or technical.md
- **Covers:** FR-CLCHECK-013, FR-CLCHECK-008, UC-CLCHECK-005 (2a)
- **Level:** integration
- **Given** `functional.md` and `technical.md`
- **When** every line naming `release.sh check changelog.d/129.md` is listed, and every line naming `changelog.d/129.md` is searched for `to be created`, `must exist` and `exists with`
- **Then** the second search finds no line; every line of the first list also contains `only while` or `consumed`; none ends with `passes.` or says `is run` without `only while`
- **Corner cases:** the pre-change lines (`technical.md` "`bash tools/release.sh check changelog.d/129.md` passes.", the #217 table row "run `bash tools/release.sh check changelog.d/129.md`") fail this case, so it is red before the change; a historical sentence ("v1.5.0 consumed …", "the fragment is not recreated") passes. Fixture copies of the two files with one such line restored make the case fail (the check is not vacuous).

## TC-003: technical.md holds exactly one sentence about the consumed fragment
- **Covers:** FR-CLCHECK-013, UC-CLCHECK-005 (3)
- **Level:** integration
- **Given** `technical.md`
- **When** it is searched for lines containing both `v1.5.0` and `consumed`
- **Then** exactly one line outside the #217 test table matches, and it also contains `only while the fragment exists` and `release.sh check changelog.d/129.md`
- **Corner cases:** zero or two such sentences fail; the sentence sits in the Documentation section (between `### Documentation` and `## Files to change`).

## TC-004: the #217 test table says the same of the check
- **Covers:** FR-CLCHECK-013, UC-CLCHECK-005 (3)
- **Level:** integration
- **Given** `technical.md`
- **When** the row `| TC-001, TC-003 |` of the table under `## Documentation fix of #217` is extracted
- **Then** the row contains `changelog.d/129.md`, `release.sh check` and `only while`
- **Corner cases:** an empty extract fails (a renamed heading is not a pass); the `TC-002` row (git diff) and the `TS-CLCHECK-005` row still say the change leaves `CHANGELOG.md` and `core/VERSION` unchanged.

## TC-005: technical.md still contains no 1.3.2
- **Covers:** FR-CLCHECK-013, UC-CLCHECK-005 (3a)
- **Level:** integration
- **Given** `technical.md` after the edit
- **When** it is searched for the literal `1.3.2`
- **Then** zero lines match
- **Corner cases:** the new sentence names `v1.5.0` and `1.5.0` only; `## 1.3.2` and `1.3.2 entry` forms are both covered by the plain literal.

## TC-006: the four places of FR-CLCHECK-012 still name the fragment
- **Covers:** FR-CLCHECK-013, FR-CLCHECK-012, UC-CLCHECK-005 (postconditions)
- **Level:** integration
- **Given** `technical.md`
- **When** the `| Documentation |` tier row, the lines under `### Documentation`, the rows of `## Files to change` and the `TS-CLCHECK-` row containing `FR-CLCHECK-008` are extracted
- **Then** each of the four extracts still contains `changelog.d/129.md`, and none contains `bump`, `## 1.3.2` or an instruction to edit `CHANGELOG.md` or `core/VERSION`
- **Corner cases:** exactly one `TS-` row realises FR-CLCHECK-008; an empty extract fails.

## TC-007: the specifications agree with the repository's released state
- **Covers:** FR-CLCHECK-013, FR-CLCHECK-008, UC-CLCHECK-005 (4, postconditions)
- **Level:** integration (real `CHANGELOG.md`, real `changelog.d/`)
- **Given** the repository
- **When** `CHANGELOG.md` is searched, whole file, for a `## 1.5.0` heading and for a `- ` entry containing `own version` and `topmost`; `changelog.d/` is listed
- **Then** the heading exists once, the entry exists, and `changelog.d/129.md` is absent (so the specifications' statement that v1.5.0 consumed it is true)
- **Corner cases:** the count of entries containing `own version` and `topmost` across `CHANGELOG.md` and `changelog.d/*.md` is exactly 1, so a recreated fragment (a second entry) fails.

## TC-008: the earlier #217 cases still pass with the fragment gone
- **Covers:** FR-CLCHECK-013, FR-CLCHECK-008, UC-CLCHECK-005 (5)
- **Level:** integration (whole `bash tests/changelog-checks.test.sh`)
- **Given** the repository without `changelog.d/129.md`
- **When** `bash tests/changelog-checks.test.sh` runs
- **Then** it exits 0 and its output has no `FAIL` line; the #217 cases that need the fragment take their consumed-fragment branch (the release entry in `CHANGELOG.md`) and do not run `release.sh check` on the missing file
- **Corner cases:** in a repository copy where the fragment is recreated, the same cases take the fragment branch and still pass.

## TC-009: the change itself edits no CHANGELOG.md, core/VERSION or fragment 129
- **Covers:** FR-CLCHECK-013, FR-CLCHECK-008, UC-CLCHECK-005 (postconditions)
- **Level:** integration (git diff against `main`)
- **Given** the change's branch and `main`
- **When** the files changed between `main` and the branch are listed
- **Then** the list contains none of `CHANGELOG.md`, `core/VERSION`, `changelog.d/129.md`
- **Corner cases:** skipped with a message when `main` is unavailable (shallow clone); the list may name `functional.md`, `technical.md` and `tests/changelog-checks.test.sh`.

# Test cases for #230: changelog checks pass wherever their text sits

Covers UC-CLCHECK-003. The changelog checks that pipe `CHANGELOG.md` and the fragments into an early-exiting `grep -q` are TC-024 and TC-029 of `tests/merge-update-docs.test.sh`, the same check in `tests/base-merge-docs.test.sh` and the one in `tests/run-time-limit.test.sh` (ADR 0008). The cases below run these real test files in a throw-away copy of the repository (the `repo_copy` helper of `tests/changelog-checks.test.sh`), never in the working tree. The long changelog of a case has at least 20000 lines, so that `cat` and `sed` are still writing when `grep` exits; each case builds its own copy and its own `CHANGELOG.md`.

Expected values are literals: the sentence of the check, and the result line of that check (`ok` / `FAIL`) in the output of the test file.

| TC | Covers | Level |
|---|---|---|
| TC-001 | FR-CLCHECK-009, UC-CLCHECK-003 | integration |
| TC-002 | FR-CLCHECK-009, UC-CLCHECK-003 | integration |
| TC-003 | FR-CLCHECK-009, UC-CLCHECK-003 | integration |
| TC-004 | FR-CLCHECK-009, UC-CLCHECK-003 (2a) | integration |
| TC-005 | FR-CLCHECK-009, UC-CLCHECK-003 (5a) | integration |
| TC-006 | FR-CLCHECK-010, UC-CLCHECK-003 | end-to-end |
| TC-007 | FR-CLCHECK-010, UC-CLCHECK-003 | integration |
| TC-008 | FR-CLCHECK-011, UC-CLCHECK-003 | integration |

## TC-001: the text on the first lines of a long CHANGELOG.md
- **Covers:** FR-CLCHECK-009, UC-CLCHECK-003 (steps 2 and 3)
- **Level:** integration
- **Given** a copy of the repository whose `CHANGELOG.md` has the TC-029 sentence ("After a conflicted update of a ready pull request whose suite fails, the change gets one review round, not two.") as a list item on line 14, followed by 20000 other lines, and a `changelog.d/` without that sentence.
- **When** `bash tests/merge-update-docs.test.sh` runs in the copy.
- **Then** the output holds the line `TC-029 the changelog entry says that a conflicted update whose suite fails gets one review round, not two` as passed, and no failure line mentions "neither CHANGELOG.md nor a changelog.d/ fragment holds".
- **Corner cases:** a writer still producing output when the reader finds its match (broken pipe under `pipefail`); the list-item bullet to strip.

## TC-002: the text on the last line of CHANGELOG.md, and in a fragment
- **Covers:** FR-CLCHECK-009, UC-CLCHECK-003 (step 2)
- **Level:** integration
- **Given** two copies: in one the sentence is the last line of a long `CHANGELOG.md` (no final newline in a variant); in the other `CHANGELOG.md` lacks it and `changelog.d/zz.md` holds it as a bare line (after other fragments sorting before it).
- **When** `bash tests/merge-update-docs.test.sh` runs in each copy.
- **Then** TC-029 passes in both.
- **Corner cases:** last line without a trailing newline; a fragment read after `CHANGELOG.md`; no `changelog.d/*.md` match at all in a variant whose text is in `CHANGELOG.md`.

## TC-003: the same check of TC-024, wherever its text sits
- **Covers:** FR-CLCHECK-009, UC-CLCHECK-003 (5a)
- **Level:** integration
- **Given** a copy whose long `CHANGELOG.md` holds the TC-024 sentence ("A ready pull request whose base branch moved is updated from it, its conflicts resolved, and checked again before it is merged, instead of stopping as `merge-failed`.") on line 3, and the same sentence in a variant on the last line.
- **When** `bash tests/merge-update-docs.test.sh` runs in each copy.
- **Then** TC-024 (`the changelog entry says that a ready pull request whose base moved is updated, resolved and checked again`) passes in both.

## TC-004: the text absent still fails, naming it
- **Covers:** FR-CLCHECK-009, UC-CLCHECK-003 (2a)
- **Level:** integration
- **Given** a copy whose long `CHANGELOG.md` and `changelog.d/` hold neither the TC-029 sentence nor the TC-024 sentence (a near miss, the sentence with "one review round" changed to "two review rounds", is present).
- **When** `bash tests/merge-update-docs.test.sh` runs in the copy.
- **Then** the test file exits non-zero, and TC-024 and TC-029 fail with a message that starts "neither CHANGELOG.md nor a changelog.d/ fragment holds" and quotes the sentence they look for.
- **Corner cases:** empty `CHANGELOG.md`; a sentence present only as part of a longer line (the TC-029 check wants it as a line of its own, so it still fails).

## TC-005: the other changelog readers behave the same
- **Covers:** FR-CLCHECK-009, UC-CLCHECK-003 (5a)
- **Level:** integration
- **Given** a copy with a long `CHANGELOG.md` holding, on its first lines, the sentence of the changelog check of `tests/base-merge-docs.test.sh` and the one of `tests/run-time-limit.test.sh` (each read from its own file), and a variant with both absent.
- **When** each of the two test files runs in the copy.
- **Then** with the sentences present, their changelog check passes; with them absent, it fails naming the sentence.

## TC-006: the whole suite passes on main
- **Covers:** FR-CLCHECK-010, UC-CLCHECK-003 (steps 1, 4, 5)
- **Level:** end-to-end
- **Given** the repository as it is, `CHANGELOG.md` (with the sentence of #225 on line 14) and the existing `changelog.d/` fragments unchanged by this change.
- **When** `tests/run.sh` runs.
- **Then** it exits 0 with no failed test; `tests/merge-update-docs.test.sh` reports TC-029 as passed, and `tests/changelog-checks.test.sh` reports `TC-010 with a new section ## 99.0.0 on top of CHANGELOG.md and no test edited, tests/run.sh exits 0` and the 99.1.0 case as passed.

## TC-007: no check is removed or weakened
- **Covers:** FR-CLCHECK-010, UC-CLCHECK-003 (step 5)
- **Level:** integration
- **Given** `tests/merge-update-docs.test.sh`, `tests/base-merge-docs.test.sh` and `tests/run-time-limit.test.sh` after the change.
- **When** each is read for its changelog checks.
- **Then** each still holds the same sentence it asserts today (the TC-024 and TC-029 sentences above, and the existing ones of the other two files), the TC-029 check still requires it as a line of its own, and the test names are unchanged (`grep -F` on the literals, not a recomputation).

## TC-008: the patch fragment for the release
- **Covers:** FR-CLCHECK-011, UC-CLCHECK-003 (step 6)
- **Level:** integration
- **Given** the change folder's result in the repository.
- **When** `changelog.d/230.md` is read, and the release checks of `tests/run.sh` (fragment format, bump level) run on it.
- **Then** the file exists, is a patch fragment in the format the other fragments use, and holds a sentence saying that changelog checks no longer fail when the text they look for sits near the top of a long changelog; the release checks accept it.
- **Corner cases:** a second fragment of the same issue number must not exist; the fragment is not edited into `CHANGELOG.md`.

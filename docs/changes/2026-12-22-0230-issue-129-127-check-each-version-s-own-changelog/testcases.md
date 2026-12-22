# Test cases: changelog checks read their own version's section (#129)

Notation: the **guard** is the topmost-section guard that `tests/run.sh` runs over the changelog checks in `tests/`. Its entry point and options (how a test points it at a fixture `tests/` folder and a fixture `CHANGELOG.md`) are set by the technical specification; the cases below use only what the specification promises: the exit status, the output naming file and line, and silence on success. Fixtures are temporary folders the test builds; the repository's own `tests/` and `CHANGELOG.md` are only read.

The repository checks live in the new offline test file for this change, run by `tests/run.sh`. Expected values are literals (file names, line numbers, version numbers), never recomputed by the guard's own logic.

| TC | Covers | Level |
|---|---|---|
| TC-001 | FR-CLCHECK-004, FR-CLCHECK-005, UC-CLCHECK-002 | integration |
| TC-002 | FR-CLCHECK-004, UC-CLCHECK-002 | integration |
| TC-003 | FR-CLCHECK-005, UC-CLCHECK-002 | integration |
| TC-004 | FR-CLCHECK-007, UC-CLCHECK-002, UC-CLCHECK-001 | integration |
| TC-005 | FR-CLCHECK-007, UC-CLCHECK-002 | integration |
| TC-006 | FR-CLCHECK-007, UC-CLCHECK-002 | integration |
| TC-007 | FR-CLCHECK-007, UC-CLCHECK-002 | integration |
| TC-008 | FR-CLCHECK-006, FR-CLCHECK-001, UC-CLCHECK-001 | integration |
| TC-009 | FR-CLCHECK-002, UC-CLCHECK-001 | integration |
| TC-010 | FR-CLCHECK-003, FR-CLCHECK-001, UC-CLCHECK-001 | end-to-end |
| TC-011 | FR-CLCHECK-004, FR-CLCHECK-005, UC-CLCHECK-002 | end-to-end |
| TC-012 | FR-CLCHECK-008, UC-CLCHECK-001 | integration |
| TC-013 | FR-CLCHECK-007, UC-CLCHECK-002 | integration |
| TC-014 | FR-CLCHECK-001, FR-CLCHECK-004 | integration |

## TC-001: the guard refuses a shell check that reads the first section
- **Covers:** FR-CLCHECK-004, FR-CLCHECK-005, UC-CLCHECK-002 (step 3 to 4)
- **Level:** integration (real guard, real fixture files)
- **Given** a fixture `tests/top.test.sh` whose line 7 is `top=$(awk '/^## / {n++} n == 1' CHANGELOG.md)`
- **When** the guard runs over the fixture `tests/`
- **Then** it exits non-zero and its output contains `top.test.sh:7`
- **Corner cases:** the same read written as `awk '/^## / {n++} n==1'` (no spaces) and `sed -n '/^## /,/^## /p' ... | head` style first-section reads are also refused when the technical specification lists them as topmost reads; the variants it lists are each a case of this test.

## TC-002: the guard refuses a Node check that reads the first section
- **Covers:** FR-CLCHECK-004, UC-CLCHECK-002
- **Level:** integration
- **Given** a fixture `tests/top.test.mjs` whose line 4 is `const top = readFileSync('CHANGELOG.md', 'utf8').split(/^## /m)[1];`
- **When** the guard runs over the fixture `tests/`
- **Then** it exits non-zero and its output contains `top.test.mjs:4`
- **Corner cases:** `.split(/^## /m).slice(1)[0]` and `sections[0]` of the same split are refused alike.

## TC-003: several topmost reads are all named
- **Covers:** FR-CLCHECK-005, UC-CLCHECK-002 (3c)
- **Level:** integration
- **Given** a fixture `tests/a.test.sh` with a topmost read on line 3, and `tests/b.test.mjs` with one on line 9 and another on line 12
- **When** the guard runs
- **Then** it exits non-zero and the output contains `a.test.sh:3`, `b.test.mjs:9` and `b.test.mjs:12`, one per offending line, and names no other line
- **Corner cases:** repeated runs give the same output (no state left behind).

## TC-004: a check that selects a section by its version heading passes
- **Covers:** FR-CLCHECK-007, UC-CLCHECK-002 (3a), UC-CLCHECK-001 (step 5)
- **Level:** integration
- **Given** fixtures that read `## 1.3.0` by heading: a shell check `awk '/^## 1\.3\.0( |$)/ {on = 1; next} /^## / {on = 0} on' CHANGELOG.md`, and a Node check selecting the section whose heading starts with `## 1.3.0`
- **When** the guard runs
- **Then** it exits 0 and prints nothing
- **Corner cases:** the version heading with and without a date suffix (`## 1.3.0` and `## 1.3.0 — 2026-12-01`); a version that is a prefix of another (`0.11.2` beside `0.11.20`) does not make the guard flag the check.

## TC-005: a check that reads the sections above a named version passes
- **Covers:** FR-CLCHECK-007, UC-CLCHECK-002 (3a)
- **Level:** integration
- **Given** a fixture check `awk '/^## 1\.2\.0( |$)/ {exit} /^## / {on = 1} on' CHANGELOG.md` (every section above `## 1.2.0`)
- **When** the guard runs
- **Then** it exits 0 and prints nothing
- **Corner cases:** this form starts at the first `## ` heading yet is not a topmost read, because it names a released version it stops at.

## TC-006: a check that searches the whole changelog passes
- **Covers:** FR-CLCHECK-007, UC-CLCHECK-002 (3a)
- **Level:** integration
- **Given** fixture checks `grep -iE 'before hook' CHANGELOG.md | grep -qi duration` and a Node check running a regex over the whole text
- **When** the guard runs
- **Then** it exits 0 and prints nothing

## TC-007: a test's own temporary CHANGELOG.md is a fixture, not a check
- **Covers:** FR-CLCHECK-007, UC-CLCHECK-002 (3b)
- **Level:** integration
- **Given** a fixture test that writes `"$WORK/CHANGELOG.md"` with `printf` and reads its first section with the topmost-read awk
- **When** the guard runs
- **Then** it exits 0 and prints nothing
- **Corner cases:** the same file also holds a real topmost read of the repository's `CHANGELOG.md` on line 20: the output names `:20` and not the fixture line.

## TC-008: the repository as merged passes the guard
- **Covers:** FR-CLCHECK-006, FR-CLCHECK-001, UC-CLCHECK-001 (step 5)
- **Level:** integration (real repository `tests/`)
- **Given** the repository's own `tests/*.test.sh` and `tests/*.test.mjs`
- **When** the guard runs over them
- **Then** it exits 0 and prints nothing
- **Corner cases:** the guard's own test file, which quotes topmost reads inside fixtures, is not flagged.

## TC-009: #76's check reads `## 0.11.2` and survives a section on top
- **Covers:** FR-CLCHECK-002, UC-CLCHECK-001 (step 3, 3a)
- **Level:** integration (real check function against fixture changelogs)
- **Given** a copy of the repository's `CHANGELOG.md` with `## 0.12.0 — 2099-01-01` and a text that mentions no earlier change added on top
- **When** #76's changelog check (the `0.11.2` check of `tests/static.test.sh`, `changelog_section CHANGELOG.md 0.11.2`) runs on that copy
- **Then** it passes, and the section it read is the one headed `## 0.11.2`
- **Corner cases:** a copy with no `## 0.11.2` section fails naming `0.11.2` (UC 3a); a copy where the `## 0.11.2` section lacks the MONOREPOS.md line fails; `## 0.11.20` on top of `## 0.11.2` is not read as `0.11.2`; adding two sections on top still passes.

## TC-010: a new release section on top breaks no changelog check
- **Covers:** FR-CLCHECK-003, FR-CLCHECK-001, UC-CLCHECK-001 (main flow, 4 and 6)
- **Level:** end-to-end (the whole offline suite on a copy of the repository)
- **Given** a copy of the repository whose `CHANGELOG.md` has a new section `## 99.0.0 — 2099-01-01` on top, with the text `Nothing else.`, and no test edited
- **When** `tests/run.sh` runs in the copy
- **Then** it exits 0 and no `not ok`/failure line names a changelog check
- **Corner cases:** the copy keeps the version of `core/VERSION` unchanged so only changelog checks can be affected by the new section; the run is also repeated with a second section added on top.

## TC-011: the suite fails on a topmost read and passes once it is fixed
- **Covers:** FR-CLCHECK-004, FR-CLCHECK-005, UC-CLCHECK-002 (main flow, steps 1 to 6)
- **Level:** end-to-end (`tests/run.sh` on a copy of the repository)
- **Given** a copy of the repository with a new file `tests/zz-topmost.test.sh` whose line 5 reads the first section of `CHANGELOG.md` by position
- **When** `tests/run.sh` runs in the copy
- **Then** it exits non-zero and its output contains `zz-topmost.test.sh:5`; the guard runs even though the new file is not in `run.sh`'s list of test files
- **When** the line is changed to read `## 0.11.2` by heading and `tests/run.sh` runs again
- **Then** the guard prints nothing and exits 0
- **Corner cases:** the guard's failure makes the whole `run.sh` status non-zero while the other tests still run.

## TC-012: CHANGELOG.md has the entry for this change
- **Covers:** FR-CLCHECK-008, UC-CLCHECK-001 (postconditions)
- **Level:** integration (reads the real `CHANGELOG.md`, by whole-file search so it never depends on position)
- **Given** the repository's `CHANGELOG.md`
- **When** the release sections of the file are split and searched for one that mentions changelog checks
- **Then** one section says that changelog checks read their own version's section and that the offline tests refuse a check that reads the topmost section (it contains `topmost` and `own version`, or the wording of the entry as released)
- **Corner cases:** the check itself names no version-by-position and passes the guard (TC-008).

## TC-013: guard output is silent on success and the failure names are exact
- **Covers:** FR-CLCHECK-007, UC-CLCHECK-002 (6)
- **Level:** integration
- **Given** a fixture `tests/` folder with no file at all, and one with only non-changelog tests (no mention of `CHANGELOG.md`)
- **When** the guard runs on each
- **Then** it exits 0 with empty output in both
- **Corner cases:** a fixture file that is not named `*.test.sh` or `*.test.mjs` (for example `tests/helper.sh` or `tests/notes.md`) holding a topmost read is ignored, since release tooling and helpers are out of scope.

## TC-014: every existing changelog check names its version
- **Covers:** FR-CLCHECK-001, FR-CLCHECK-004
- **Level:** integration (reads the real `tests/`)
- **Given** the real `tests/*.test.sh` and `tests/*.test.mjs`
- **When** the changelog checks that name a version are listed (`static.test.sh` 0.11.0, 0.11.2, 1.0.0, 1.2.0; `supervisor-priority.test.sh` above 0.11.2; `ai-requests.test.sh` above 0.15.1, 1.2.0, 1.2.4; `launch-without-label.test.sh` above 0.16.0; `log-groups.test.sh` 0.9.0; `progress-comment.test.sh` 0.11.0; `run-summary.test.sh` 0.15.0; `priority-migration-docs.test.sh` 1.2.5)
- **Then** each of those files still contains its literal version in a changelog read, and the files `static.test.sh`'s TC-026 (`folder_rules_entry_problem`) and `testing-rules.test.sh`'s `changelog_entry` read by version or whole file, never by position
- **Corner cases:** the check that formerly read the topmost section (#76's) now reads `0.11.2`, and the literal `n == 1` first-section awk is found in no test file outside guard fixtures.

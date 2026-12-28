# Changelog checks: each reads its own version's section

## Purpose

Some of the factory's offline tests check what `CHANGELOG.md` says about one change. A check that reads the topmost section reads whatever release is newest: it passes while its change is on top and breaks as soon as a later release adds its own section (#76's check broke when #79 added its section; #115 fixed another one). Every changelog check must read the section of the version it belongs to, and the offline tests must refuse a check that reads the topmost section. Use case of request #127.

## Actors

- **Maintainer**: releases the factory and adds sections on top of `CHANGELOG.md`; runs the offline tests.
- **Test author**: the tests stage agent (or a person) that writes a changelog check in `tests/`.

## Definitions

- **Changelog check**: an offline test in `tests/` (a `tests/*.test.sh` or `tests/*.test.mjs` file) that reads `CHANGELOG.md` of this repository to check an entry of a change.
- **Topmost-section read**: a changelog check that takes the first `## ` section of `CHANGELOG.md` by its position (the first, the latest, the newest, the top), whatever version it is, instead of selecting a section by its version heading.

## Scope

- The changelog checks in `tests/`.
- A guard in the offline tests (`tests/run.sh`) that detects topmost-section reads.
- The change's changelog fragment, `changelog.d/129.md`, which the daily release turns into a `CHANGELOG.md` entry (`docs/RELEASING.md`). Release v1.5.0 did so and removed the fragment: the entry now sits in the 1.5.0 section of `CHANGELOG.md`.
- The technical specification of this subject (`technical.md`), as far as it states what the change adds to the changelog (#217), and both specifications' wording of the fragment now that v1.5.0 consumed it (#235).

## Exclusions

- Fake issues in the tests: the sibling use case of #127.
- The `factory-testing-rules` skill (the testing-rules use case of #127).
- Release tooling and gates that legitimately read the topmost section of `CHANGELOG.md` outside `tests/*.test.sh` and `tests/*.test.mjs` (the release workflow, the `green` gate, `factory update`).
- Changelog fixtures that a test writes itself (a test's own temporary `CHANGELOG.md`): only reads of the repository's `CHANGELOG.md` are changelog checks.

## Behaviour

### What a changelog check reads

A changelog check names, in its code, the version whose section it reads, and reads it in one of these ways:

1. **Its own section**: the `## <version>` section, from its heading to the next `## ` heading, the version matched exactly (`## 0.11.2` never matches `## 0.11.20`).
2. **The sections above a released version**: every section above a named, already released `## <version>` heading, for a change whose release version was not known when its test was written. Adding a newer section on top keeps the change's own text inside what the check reads.
3. **The whole file**: a search of the whole changelog for what the entry says, in any section.

None of these breaks when a new release section is added on top of the changelog.

### Where the text sits does not change the result

A changelog check passes when the text it looks for is in what it reads, and fails when it is not, wherever that text sits: near the top of a long `CHANGELOG.md`, at its end, or in a `changelog.d/` fragment. Moving an entry from its `changelog.d/` fragment into `CHANGELOG.md` at release time, unchanged, keeps the check passing (#230: TC-029 of `tests/merge-update-docs.test.sh` failed on `main` once the 1.5.0 release moved its sentence near the top of `CHANGELOG.md`, although the sentence was there, and TC-010 of `tests/changelog-checks.test.sh` failed with it because its nested suite runs that test).

### The guard

- The offline tests include a guard that scans the changelog checks in `tests/` and fails when one is a topmost-section read.
- Its failure message names each offending file and line.
- When no changelog check reads the topmost section, the guard passes, silently like the other passing cases.
- Every existing changelog check passes the guard: one that reads the topmost section today is changed to read its own version's section (the version whose release brought its change).

## Failure flows

- A test author writes a check that reads the topmost section → the offline tests fail, naming the file and line of the check.
- A check names a version that has no section in `CHANGELOG.md` → that check fails, naming the version (the check's own behaviour, unchanged here).
- The text a check looks for is in neither `CHANGELOG.md` nor a `changelog.d/` fragment → that check fails with its own message, as before.

## Requirements

- **FR-CLCHECK-001**: Every changelog check in `tests/` reads `CHANGELOG.md` through a version its code names: that version's own section, the sections above that released version, or a search of the whole file; none reads the topmost section by position.
- **FR-CLCHECK-002**: #76's changelog check reads the `## 0.11.2` section and passes when a new section (for example `## 0.12.0`, or any version above the current one) is added on top of `CHANGELOG.md`.
- **FR-CLCHECK-003**: Adding a new release section on top of `CHANGELOG.md`, with text that mentions none of the earlier changes, leaves every existing changelog check passing.
- **FR-CLCHECK-004**: The offline tests (`tests/run.sh`) include a guard that fails when a `tests/*.test.sh` or `tests/*.test.mjs` file contains a changelog check that reads the topmost section of `CHANGELOG.md` by position.
- **FR-CLCHECK-005**: The guard's failure message names the file and the line of each topmost-section read it finds.
- **FR-CLCHECK-006**: The guard passes on the repository as merged: no changelog check in `tests/` reads the topmost section.
- **FR-CLCHECK-007**: The guard does not fail on a check that selects a section by its version heading, nor on one that reads the sections above a named version, nor on one that searches the whole changelog.
- **FR-CLCHECK-008**: The change adds the changelog fragment `changelog.d/129.md` (`Step: patch`, a `### Changes` entry), saying that changelog checks read their own version's section and that the offline tests refuse one that reads the topmost section. The fragment holds the entry until the daily release turns it into a `CHANGELOG.md` section and removes it (release v1.5.0 did); from then on the entry is in that section and the fragment is not recreated. The change itself edits neither `CHANGELOG.md` nor `core/VERSION`; the daily release writes the entry and the version from the fragment (`docs/RELEASING.md`).
- **FR-CLCHECK-009**: A changelog check in `tests/` that reads `CHANGELOG.md` (with or without the `changelog.d/` fragments) passes whenever the text it looks for is present in what it reads, whatever the line of that text: the first lines of `CHANGELOG.md`, its last line, or a fragment. It fails only when that text is absent.
- **FR-CLCHECK-010**: On `main`, the whole offline suite (`tests/run.sh`) passes, TC-029 of `tests/merge-update-docs.test.sh` and TC-010 of `tests/changelog-checks.test.sh` included, with `CHANGELOG.md` and the existing `changelog.d/` fragments unchanged; each check still asserts the same text it asserts today (no check is removed or weakened).
- **FR-CLCHECK-011**: The change leaves a patch fragment `changelog.d/230.md` saying that changelog checks no longer fail when the text they look for sits near the top of a long changelog, so that a new version is released after the failed release of v1.5.0.
- **FR-CLCHECK-012**: `docs/specifications/changelog-checks/technical.md` describes the change's changelog work as the `changelog.d/129.md` fragment in each place that names it (the Documentation tier row, the Documentation section, the Files to change table and the row of the requirement realising FR-CLCHECK-008). It mentions no `## 1.3.2` section added to `CHANGELOG.md` and no `core/VERSION` bump as part of the change; where it names `core/VERSION` or `CHANGELOG.md` as changelog work, it says the change leaves them unchanged (#217).
- **FR-CLCHECK-013**: `docs/specifications/changelog-checks/functional.md` and `technical.md` state that release v1.5.0 consumed `changelog.d/129.md` into the 1.5.0 section of `CHANGELOG.md`. Neither says in the present tense that `changelog.d/129.md` exists, nor asks for it to be created, nor presents `bash tools/release.sh check changelog.d/129.md` as a command that passes or is run now: `technical.md` holds one sentence saying that v1.5.0 consumed the fragment and that this check runs only while the fragment exists, and its #217 test table says the same of the check. `technical.md` still contains no `1.3.2` (#235).

## Acceptance criteria

- A new `## 0.12.0` section (or any version above the current one) on top of `CHANGELOG.md` → #76's check still passes, reading `## 0.11.2`, and so does every other changelog check.
- A new test file in `tests/` whose check reads the topmost section of `CHANGELOG.md` → `tests/run.sh` fails, and its output names that file and line.
- A new test that reads `## 1.3.0` by its heading, or the sections above `## 1.2.0` → the guard passes.
- The repository as merged → the guard passes.
- `changelog.d/129.md` holds the entry until the daily release turns it into a `CHANGELOG.md` section (1.5.0); the change itself adds no `CHANGELOG.md` section and does not modify `core/VERSION`.
- `technical.md` of this subject → one sentence says that v1.5.0 consumed `changelog.d/129.md` and that `bash tools/release.sh check changelog.d/129.md` runs only while the fragment exists; no line of it or of `functional.md` says the fragment exists now or that the check passes now; a search of `technical.md` for `1.3.2` still finds nothing.
- `technical.md` of this subject → its Documentation row and section, its Files to change table and its FR-CLCHECK-008 row name `changelog.d/129.md`; a search of it for `1.3.2` finds nothing, and it names `core/VERSION` only to say the change leaves it unchanged.
- The sentence TC-029 of `tests/merge-update-docs.test.sh` looks for sits on line 14 of `CHANGELOG.md` and in no fragment → TC-029 passes; with the sentence on the last line of `CHANGELOG.md`, or only in a fragment, it passes too; with the sentence nowhere, it fails with its message.
- `tests/run.sh` on `main` with this change → every test passes.

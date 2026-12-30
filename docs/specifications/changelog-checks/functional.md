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
- The change's changelog fragment, `changelog.d/129.md`, which the daily release turns into a `CHANGELOG.md` entry (`docs/RELEASING.md`).
- The technical specification of this subject (`technical.md`), as far as it states what the change adds to the changelog (#217).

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
- A Node check (`tests/*.test.mjs`) that reads `CHANGELOG.md` into a variable in one statement and takes the topmost section of that variable in a later statement is a topmost-section read too, and the guard refuses it (#216). Example: `const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');` then `const top = text.split(/^## /m)[1];`. The same holds when the split of that variable is kept in another variable and its first section is taken later (`const sections = text.split(/^## /m);` then `sections[1]`). The guard names the line that takes the topmost section.
- A Node check that reads a changelog fixture it built itself in a temporary directory is no changelog check, and the guard leaves it alone whatever section it takes (#255). The temporary directory may be written in any of these forms: a variable whose assignment calls `mkdtemp`/`mkdtempSync` anywhere in its right-hand side (`const dir = realpathSync(mkdtempSync(...))`), a variable declared earlier and assigned on a separate line (`let dir;` then `dir = mkdtempSync(...)`, also inside a `beforeEach`), or `tmpdir()` / `os.tmpdir()` as the first argument of the path (`join(os.tmpdir(), 'x', 'CHANGELOG.md')`). A read of the repository's `CHANGELOG.md` keeps being refused: a path whose first part is no such directory, and a file that only imports `mkdtempSync` or `tmpdir` without assigning a directory from them.
- What the guard still does not see, stated so nobody relies on more: a read whose single statement spans several lines, a heading pattern built in a variable, and a changelog text passed through a function or another file. Review catches those.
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
- **FR-CLCHECK-008**: The change leaves the changelog fragment `changelog.d/129.md` (`Step: patch`, a `### Changes` entry), saying that changelog checks read their own version's section and that the offline tests refuse one that reads the topmost section. The change itself edits neither `CHANGELOG.md` nor `core/VERSION`; the daily release writes the entry and the version from the fragment (`docs/RELEASING.md`).
- **FR-CLCHECK-009**: A changelog check in `tests/` that reads `CHANGELOG.md` (with or without the `changelog.d/` fragments) passes whenever the text it looks for is present in what it reads, whatever the line of that text: the first lines of `CHANGELOG.md`, its last line, or a fragment. It fails only when that text is absent.
- **FR-CLCHECK-010**: On `main`, the whole offline suite (`tests/run.sh`) passes, TC-029 of `tests/merge-update-docs.test.sh` and TC-010 of `tests/changelog-checks.test.sh` included, with `CHANGELOG.md` and the existing `changelog.d/` fragments unchanged; each check still asserts the same text it asserts today (no check is removed or weakened).
- **FR-CLCHECK-011**: The change leaves a patch fragment `changelog.d/230.md` saying that changelog checks no longer fail when the text they look for sits near the top of a long changelog, so that a new version is released after the failed release of v1.5.0.
- **FR-CLCHECK-012**: `docs/specifications/changelog-checks/technical.md` describes the change's changelog work as the `changelog.d/129.md` fragment in each place that names it (the Documentation tier row, the Documentation section, the Files to change table and the row of the requirement realising FR-CLCHECK-008). It mentions no `## 1.3.2` section added to `CHANGELOG.md` and no `core/VERSION` bump as part of the change; where it names `core/VERSION` or `CHANGELOG.md` as changelog work, it says the change leaves them unchanged (#217).
- **FR-CLCHECK-013**: In a `tests/*.test.mjs` file, when a variable is assigned the text of `CHANGELOG.md` (a `readFileSync` of a path naming `CHANGELOG.md`, with or without `new URL(...)`, `fs.` or `node:fs`) and a later line takes the topmost section of that variable by position (`<variable>.split(/^## /m)[1]`, `.slice(1)[0]`, `.shift()`, `.at(...)`, or a variable holding that split indexed as FR-CLCHECK-004 already refuses), the guard fails and names the file and that later line. On the same variable, selecting a section by its version heading, reading the sections above a named version, or searching the whole text passes (FR-CLCHECK-007).
- **FR-CLCHECK-014**: The guard still passes on the repository as merged with FR-CLCHECK-013 in place (FR-CLCHECK-006), and the documented known limit of the guard no longer lists the two-statement Node read among what it does not see. The change has a `changelog.d/` fragment saying the guard now also refuses a Node check that reads `CHANGELOG.md` into a variable and takes its topmost section on a later line.

- **FR-CLCHECK-015**: In a `tests/*.test.mjs` file, a variable assigned the text of a `CHANGELOG.md` read through `join(...)`/`resolve(...)`/`path.join(...)`/`path.resolve(...)` whose first argument is a temporary directory is not a changelog text, and a later topmost-section read of it (FR-CLCHECK-013) passes the guard. A temporary directory is `tmpdir()`, `os.tmpdir()`, or a variable that an earlier line of the same file assigns (with `const`, `let`, `var`, or a bare `<name> =` assignment to a variable declared before) from a right-hand side containing a `mkdtemp(` or `mkdtempSync(` call, directly or wrapped (`realpathSync(mkdtempSync(...))`, `await fs.mkdtemp(...)`).
- **FR-CLCHECK-016**: The guard still refuses, naming the file and the indexing line as FR-CLCHECK-013 says: a read whose path's first argument is any other variable or a literal (`join(root, 'CHANGELOG.md')`), a `new URL(...)` path, and a read in a file whose only mention of `mkdtempSync`, `mkdtemp` or `tmpdir` is an `import` line. A variable counts as a temporary directory only from the line that assigns it onwards, and only in its own file.
- **FR-CLCHECK-017**: The guard still passes on the repository as merged (FR-CLCHECK-006), including `tests/supervisor.test.mjs`. The guard's description in `technical.md` (pattern 6) and the header comment of `tests/changelog-guard.sh` name the temporary-directory forms of FR-CLCHECK-015. The change has a patch fragment `changelog.d/255.md` saying that the changelog guard no longer reports a Node test that reads a changelog fixture it built in a temporary directory (wrapped `mkdtempSync`, a directory assigned on a separate line, or `os.tmpdir()`).
- **FR-CLCHECK-018**: `tests/changelog-checks.test.sh` pins FR-CLCHECK-016 for a repository read through `join(root, 'CHANGELOG.md')` with two cases, each a fixture `tests/*.test.mjs` on which the guard must fail and print exactly one report line, naming that file and the line that takes the topmost section (`text.split(/^## /m)[1]`), never the import or read line: (a) the file begins with `import { mkdtempSync, readFileSync } from 'node:fs';`, assigns no directory from `mkdtempSync`, then has `const text = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');` and the topmost split; (b) the same file with, before the read, a line `const dir = mkdtempSync(join(tmpdir(), 'x-'));` that the read does not use. The case fails when the guard passes such a file, so a later widening of the temporary-directory detection that exempts either file breaks the offline tests (#256).
- **FR-CLCHECK-019**: The change of #256 adds tests only: `tests/changelog-guard.sh`, its behaviour and every other test stay as they are, and the whole offline suite (`tests/run.sh`) passes with it. Like every factory-built change it leaves a changelog fragment, `changelog.d/256.md`, whose first line is `Step: patch` (the `green` gate refuses a change without one; a tests-only change is a patch step). Apart from files under `docs/`, that fragment is its only file other than `tests/changelog-checks.test.sh`. Its check (TC-055) takes the change's files from the commits of the branch whose message names #256, not from the whole diff against `main`, so it passes on any other branch, and once #256 is merged it finds no such commit; while `changelog.d/256.md` exists, the check requires its `Step: patch` first line, and after the daily release has removed the fragment it checks nothing about it.
- **FR-CLCHECK-020**: No document of this subject says the change of #256 leaves no `changelog.d/` fragment (#270): `technical.md` (its TC-055 row, the sentence after its Files to change table and its TS-CLCHECK-016 row) and TC-055 with its coverage row in `docs/changes/2026-12-30-1436-issue-256-129-216-changelog-guard-regression-test/testcases.md` say, as FR-CLCHECK-019 does, that the change leaves the `Step: patch` fragment `changelog.d/256.md`, that it is its only file outside `tests/changelog-checks.test.sh` and `docs/`, and that TC-055 selects the change's files by the commits whose message names #256. The change of #270 edits only documents under `docs/` and leaves its own patch fragment `changelog.d/270.md`; it changes no test and no script.

## Acceptance criteria

- A new `## 0.12.0` section (or any version above the current one) on top of `CHANGELOG.md` → #76's check still passes, reading `## 0.11.2`, and so does every other changelog check.
- A new test file in `tests/` whose check reads the topmost section of `CHANGELOG.md` → `tests/run.sh` fails, and its output names that file and line.
- A new test that reads `## 1.3.0` by its heading, or the sections above `## 1.2.0` → the guard passes.
- The repository as merged → the guard passes.
- `changelog.d/129.md` exists with the entry; the change adds no `CHANGELOG.md` section and does not modify `core/VERSION`.
- `technical.md` of this subject → its Documentation row and section, its Files to change table and its FR-CLCHECK-008 row name `changelog.d/129.md`; a search of it for `1.3.2` finds nothing, and it names `core/VERSION` only to say the change leaves it unchanged.
- The sentence TC-029 of `tests/merge-update-docs.test.sh` looks for sits on line 14 of `CHANGELOG.md` and in no fragment → TC-029 passes; with the sentence on the last line of `CHANGELOG.md`, or only in a fragment, it passes too; with the sentence nowhere, it fails with its message.
- `tests/run.sh` on `main` with this change → every test passes.
- A new `tests/*.test.mjs` whose line 3 is `const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');` and line 4 `const top = text.split(/^## /m)[1];` → the guard fails and names that file at line 4. The same file with line 4 `const sections = text.split(/^## /m);` and line 5 `const top = sections[1];` → it names line 5.
- The same `text` variable split and searched for `## 1.3.0` by its heading → the guard passes.
- A new `tests/*.test.mjs` that builds `CHANGELOG.md` in `const dir = realpathSync(mkdtempSync(join(tmpdir(), 'x-')));`, reads it with `const text = readFileSync(join(dir, 'CHANGELOG.md'), 'utf8');` and takes `text.split(/^## /m)[1]` → the guard passes. The same with `let dir;` and, on a later line, `dir = mkdtempSync(join(tmpdir(), 'x-'));` inside a `beforeEach`, or with the read `readFileSync(join(os.tmpdir(), 'x', 'CHANGELOG.md'), 'utf8')` → it passes too.
- The same file reading `join(root, 'CHANGELOG.md')`, or with only `import { mkdtempSync, tmpdir } ...` and no directory assigned from them → the guard fails and names the line that takes the topmost section.
- The change of #255 ships with `changelog.d/255.md` (`Step: patch`).
- The change of #216 ships with a `changelog.d/` fragment saying the guard now also refuses a Node check that reads `CHANGELOG.md` into a variable and takes its topmost section on a later line.
- A fixture `tests/*.test.mjs` with line 1 `import { mkdtempSync, readFileSync } from 'node:fs';`, a `const text = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');` and on line N `const top = text.split(/^## /m)[1];` → the guard fails and prints exactly `<dir>/<file>:N: ...`; the same with an unused `const dir = mkdtempSync(join(tmpdir(), 'x-'));` before the read → it fails the same way. A guard that passed either file would make `tests/changelog-checks.test.sh` fail (#256).
- The change of #256 edits no file outside `tests/changelog-checks.test.sh`, its own specification documents and its fragment `changelog.d/256.md`, whose first line is `Step: patch`. On a branch that has no commit naming #256, TC-055 passes.
- `technical.md` of this subject and the #256 `testcases.md` → a search for "no fragment", "No `changelog.d/256.md`" or "`changelog.d/256.md` does not exist" finds nothing; their TC-055 and FR-CLCHECK-019 rows name the `Step: patch` fragment `changelog.d/256.md` and the selection of the change's files by the commits naming #256 (#270).

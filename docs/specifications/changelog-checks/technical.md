# Technical specification: changelog checks read their own version's section (#129)

Functional specification: `functional.md`. Test cases: `docs/changes/2026-12-22-0230-issue-129-127-check-each-version-s-own-changelog/testcases.md`. Use cases: `docs/use-cases/changelog-checks/`.

## Design

One new guard script, run by `tests/run.sh`, plus the tests of the guard. No new dependency, no API. The existing changelog checks already read a named version (#115 and the earlier fixes), so no existing test needs a rewrite: the guard is what keeps it so (TC-014 pins it).

| Tier | Change |
|---|---|
| Bash scripts / tests | new `tests/changelog-guard.sh`, `tests/run.sh` calls it, new `tests/changelog-checks.test.sh` |
| Supervisor (Node) | not affected: no supervisor behaviour changes |
| Prompts, skills, evals | not affected: the `factory-testing-rules` skill is out of scope (functional Exclusions) |
| Persistence, migrations, API | not affected: nothing stored, no contract |
| Documentation | `CHANGELOG.md` entry and `core/VERSION` bump |

### The guard: `tests/changelog-guard.sh [<tests dir>]`

- Entry point: `bash tests/changelog-guard.sh [<tests dir>]`. The folder defaults to the `tests/` folder next to the script; a test passes a fixture folder. It only reads files, writes nothing, keeps no state.
- Scanned files: `<dir>/*.test.sh` and `<dir>/*.test.mjs`, not recursive. Any other file (`helper.sh`, `notes.md`, `fixtures/`) is ignored (TC-013). An absent or empty folder passes.
- Output: nothing and exit 0 when no topmost read is found. Otherwise one line per offending source line, `<dir>/<file>:<line>: reads the topmost section of CHANGELOG.md by position; read the section of its own version (## <version>)`, then exit 1. Lines are in file name order, then line order (TC-003).
- Which `CHANGELOG.md` mention counts. A line of a `.sh` file counts only if it names `CHANGELOG.md` outside a path of a fixture the test builds: mentions matching `\$[{(A-Za-z_][^ "']*/CHANGELOG\.md` (such as `"$WORK/CHANGELOG.md"`, `$V9/CHANGELOG.md`) are removed from the line before the patterns below are tried (TC-007). In a `.mjs` file every mention counts (a Node check reaches the file as `'../CHANGELOG.md'`).
- Heredoc bodies of a `.sh` file are skipped (lines after `<<`, `<<-`, quoted or not, up to the delimiter line): they hold the fixtures that a test writes, such as the topmost-read examples of `tests/testing-rules.test.sh` (TC-008). The guard's own test file must therefore write its topmost-read fixtures with heredocs, never `printf` or `echo` strings.

Topmost-read patterns (a line that names the changelog and matches one is flagged; each variant is a case of TC-001/TC-002):

1. `.sh`, awk counter: `n++` (or `count++`, any identifier) in a `/^## /` rule and a test `<identifier> *== *1` on the same line, with or without spaces (`n == 1`, `n==1`). Heading selection by version (`/^## 1\.3\.0( |$)/`, `index($0, "## 1.3.0")`) has no counter and does not match; neither does `awk '/^## 1\.2\.0( |$)/ {exit} /^## / {on = 1} on'` (TC-004, TC-005).
2. `.sh`, sed range: `sed -n '/^## /,/^## /p'`.
3. `.sh`, first heading by position: `grep -m 1 '^## '` / `grep -m1 "^## "`, and `grep '^## ' ... | head -1` / `head -n 1`.
4. `.mjs`, indexed split: `.split(/^## /m)[1]`, `.split(/^## /m).slice(1)[0]`, `.split(/^## /m).shift()`, `.split(/^## /m).at(...)` on the same line.
5. `.mjs`, indexed variable: a variable assigned from a `.split(/^## /…)` (`const sections = …`), then `sections[0]` when the split was `.slice(1)`d, or `sections[1]` when it was not, or `sections.at(0)`/`sections.shift()` in the first case. Only a literal index counts; `.find(...)`, `.filter`, `for … of` and whole-text regexes pass (TC-006).

6. `.mjs`, changelog text in a variable (#216, FR-CLCHECK-009): a line that assigns a variable from a single-statement `readFileSync(...)` naming `CHANGELOG.md` (`const|let|var <name> = readFileSync(...)`, also `fs.readFileSync`, `node:fs`, with or without `new URL(...)`) records `<name>` as a changelog text, in file order. On each later line, `<name>.split(/^## /…)` counts as naming the changelog, exactly like a `CHANGELOG.md` mention on that line: patterns 4 and 5 then apply to it (the one-line indexed split, and a split kept in a variable that is indexed on a later line). The report names the line that indexes, never the read line (TC-015, TC-016). Rules:
   - Only variables recorded on an earlier line count (TC-026); only variables assigned from a read naming `CHANGELOG.md` (TC-023, TC-022 for `README.md`); state is per file and reset at the first line of each file (TC-025: text passed through another file is not seen).
   - `.find(...)`, `.filter`, `for … of`, `.indexOf`, `.includes`, whole-text regexes and `split` on a version heading or string pass, as in pattern 5 (TC-020, TC-021).
   - A read through `join(...)`/`resolve(...)`/`path.join(...)` is not recorded when its first argument is `tmpdir()` or a variable assigned on an earlier line of the file from a `mkdtemp(...)`/`mkdtempSync(...)` call (`const dir = mkdtempSync(...)`, also `await`, `fs.`): that is a fixture changelog the test builds, not the repository's (TC-022). Any other first argument, a literal or a `new URL(...)` path is recorded (TC-019, `join(root, 'CHANGELOG.md')` is refused). An `import` of `mkdtempSync` or `tmpdir` changes nothing.
   - The assignment line is recorded and skipped by the other patterns; it is never reported itself.

Known limit, stated so nobody relies on more: the guard is line-based. A read whose single statement spans several lines, a heading pattern built in a variable, and a changelog text passed through a function or another file are not seen. A changelog text read into a variable and split on a later line in the same file is seen (#216). The guard catches the forms agents write; review catches the rest. The header comment of `tests/changelog-guard.sh` and the paragraph of `functional.md` say the same (TC-031).

Concurrency, errors: none (single pass, no shared state). A file that cannot be read is reported as `<dir>/<file>:0: cannot be read` and fails the guard.

Implementation notes: one `awk` program over all files, `FILENAME`/`FNR` for the report; bash 4 only; shellcheck-clean (`tests/run.sh` lints `tests/*.sh`). #216 change, in the `.mjs` branch only: arrays `tname[]` (changelog text variables, `ntext` count) and flag `tmpseen`, reset at `FNR == 1`. Per line, in order: set `tmpseen` on `mkdtemp|tmpdir\(`; if the line has `readFileSync\(` and `CHANGELOG\.md`, a `const|let|var <name> =` and no split, record the name (unless `tmpseen` and the path starts with `join(`/`resolve(`/`path.`) and `next`; compute `named = /CHANGELOG\.md/ || (^|[^A-Za-z0-9_$.])<tname>\.split\(/\^## ` for any recorded name; run the existing indexed-split and split-variable blocks under `named` instead of `/CHANGELOG\.md/`; then the existing variable-use loop. No change to the `.sh` branch, the output format or the exit status.

### `tests/run.sh`

- After the loop over the listed tests and before the supervisor line, add `echo "== changelog guard"; bash tests/changelog-guard.sh || rc=1`. It scans the `tests/` folder by glob, so a new test file is covered without being listed (TC-011). A failure sets `rc` and the other tests still run.
- Add `tests/changelog-checks.test.sh` to the listed tests, and skip it when `FACTORY_NESTED_RUN=1` is set (the new test runs `tests/run.sh` on a copy in TC-010 and TC-011; without the variable the copy would run the test again, endlessly). `run.sh` does not otherwise read the variable; the new test sets it for its nested runs.
- `bash -n` and shellcheck already cover `tests/*.sh`, so `changelog-guard.sh` is checked.

### Existing checks

Read in full in this change, none rewritten (TC-014): `static.test.sh` (0.10.0 via `changelog_section`, 0.11.0, 0.11.2, above 1.0.0, 1.2.0; the `before hook` check searches the whole file), `supervisor-priority.test.sh` (above 0.11.2), `ai-requests.test.sh` (above 0.15.1, 1.2.0, 1.2.4; `release_problems` reads 1.2.2 from a text it is given), `launch-without-label.test.sh` (above 0.16.0), `log-groups.test.sh` (0.9.0), `progress-comment.test.sh` (0.11.0), `run-summary.test.sh` (0.15.0), `priority-migration-docs.test.sh` (1.2.5), `testing-rules.test.sh` (`changelog_entry`, whole file). #76's check (`static.test.sh`, `changelog_section CHANGELOG.md 0.11.2`) already reads `## 0.11.2`; nothing to change.

### Documentation

- `CHANGELOG.md`: new section `## 1.3.2 — 2026-12-22` with a `### Changes` entry: changelog checks read the section of their own version, and the offline tests (`tests/changelog-guard.sh`, run by `tests/run.sh`) refuse a check that reads the topmost section, naming file and line. It contains the words `topmost` and `own version` (TC-012).
- `core/VERSION`: `1.3.2` (the release checks tie it to the top section).
- No other document changes. Manual follow-ups: none.

## Files to change

| File | Change |
|---|---|
| `tests/changelog-guard.sh` | new: the guard |
| `tests/run.sh` | run the guard; list the new test; honour `FACTORY_NESTED_RUN` |
| `tests/changelog-checks.test.sh` | new: tests of the guard and of the repository's checks |
| `CHANGELOG.md`, `core/VERSION` | 1.3.2 entry and version |

## Test files per test case

All in `tests/changelog-checks.test.sh` (offline, bash, fixtures in a `mktemp -d` folder, literal expected values; the file writes its fixtures with heredocs so the guard does not flag it):

| TC | How |
|---|---|
| TC-001, TC-002, TC-003 | fixture `tests/` folders, run the guard, check status and `file:line` in the output |
| TC-004, TC-005, TC-006, TC-007, TC-013 | fixture folders, status 0 and empty output |
| TC-008 | the guard on the real `tests/` |
| TC-009 | extract `changelog_section` from `tests/static.test.sh` (awk from its definition line to the closing `}`), source it, run it on copies of `CHANGELOG.md` with sections added on top, apply #76's grep |
| TC-010, TC-011 | `rsync`-less copy (`cp -R` without `.git`) of the repository, `FACTORY_NESTED_RUN=1 bash tests/run.sh` in the copy |
| TC-012 | whole-file search of the real `CHANGELOG.md` |
| TC-014 | `grep -F` of each literal version in each named file; no `n == 1` outside guard fixtures |

| ID | Requirement | Realised by |
|---|---|---|
| TS-CLCHECK-001 | FR-CLCHECK-001, 002, 003 | existing checks kept as they are; pinned by TC-009, TC-010, TC-014 |
| TS-CLCHECK-002 | FR-CLCHECK-004, 005 | `tests/changelog-guard.sh` patterns and report; `file:line` output |
| TS-CLCHECK-003 | FR-CLCHECK-004, 006 | `run.sh` runs the guard over the `tests/` glob; the repository passes |
| TS-CLCHECK-004 | FR-CLCHECK-007 | patterns match counters and positions only; fixture paths and heredocs skipped |
| TS-CLCHECK-005 | FR-CLCHECK-008 | `CHANGELOG.md` 1.3.2 entry, `core/VERSION` |

## Change #216: a Node topmost read split over two statements

Functional: FR-CLCHECK-009, FR-CLCHECK-010, UC-CLCHECK-003. Test cases: `docs/changes/2026-12-25-0539-issue-216-127-129-changelog-guard-catch-a-node-to/testcases.md` (TC-015 to TC-032). Pattern 6 above is the design. Tiers: bash tests/guard only; supervisor, prompts, skills, persistence, API: not affected. No migration, nothing stored.

| File | Change |
|---|---|
| `tests/changelog-guard.sh` | `.mjs` branch as in pattern 6 and its implementation notes; header comment: narrow the limit (TC-031) |
| `tests/changelog-checks.test.sh` | TC-015 to TC-031 (new cases, fixtures by heredoc, one fixture folder per case; TC-030 and TC-029 run `FACTORY_NESTED_RUN=1 bash tests/run.sh` on a copy without `.git`) |
| `changelog.d/216.md` | new fragment, `Step: patch`, `### Changes` entry with `Node`, `CHANGELOG.md`, `variable`, `topmost`, `later line` (TC-032) |
| `docs/specifications/changelog-checks/functional.md` | line 48: the limit lists three items, not the two-statement read (TC-031) |

| TC | How |
|---|---|
| TC-015 to TC-027 | fixture folders; run the guard; compare status and the exact output lines (literals) |
| TC-028 | the guard on the real `tests/`, no argument and with `tests/` |
| TC-029, TC-030 | copy of the repository, `FACTORY_NESTED_RUN=1 bash tests/run.sh` in it; TC-030 then edits line 4 and reruns |
| TC-031, TC-032 | `grep` of the header, `functional.md`, `technical.md` and `changelog.d/*.md` |

Risk: a false positive on a real test blocks CI; mitigated by TC-028/TC-029 and by recording only reads that name `CHANGELOG.md`. Manual follow-ups: none (all files are within the paths the code stages may edit).

| ID | Requirement | Realised by |
|---|---|---|
| TS-CLCHECK-006 | FR-CLCHECK-009 | pattern 6: recorded changelog text variables; split patterns applied to `<name>.split(/^## /…)` lines |
| TS-CLCHECK-007 | FR-CLCHECK-010 | repository passes (TC-028/029); limit paragraphs narrowed; `changelog.d/216.md` |

Refactoring: none.

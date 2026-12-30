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
| Documentation | new fragment `changelog.d/129.md`; `CHANGELOG.md` and `core/VERSION` unchanged (the daily release writes them) |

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

6. `.mjs`, changelog text in a variable (#216, FR-CLCHECK-013): a line that assigns a variable from a single-statement `readFileSync(...)` naming `CHANGELOG.md` (`const|let|var <name> = readFileSync(...)`, also `fs.readFileSync`, `node:fs`, with or without `new URL(...)`) records `<name>` as a changelog text, in file order. On each later line, `<name>.split(/^## /…)` counts as naming the changelog, exactly like a `CHANGELOG.md` mention on that line: patterns 4 and 5 then apply to it (the one-line indexed split, and a split kept in a variable that is indexed on a later line). The report names the line that indexes, never the read line (TC-015, TC-016). Rules:
   - Only variables recorded on an earlier line count (TC-026); only variables assigned from a read naming `CHANGELOG.md` (TC-023, TC-022 for `README.md`); state is per file and reset at the first line of each file (TC-025: text passed through another file is not seen).
   - `.find(...)`, `.filter`, `for … of`, `.indexOf`, `.includes`, whole-text regexes and `split` on a version heading or string pass, as in pattern 5 (TC-020, TC-021).
   - A read through `join(...)`/`resolve(...)`/`path.join(...)`/`path.resolve(...)` is not recorded when its first argument is `tmpdir()` or `os.tmpdir()` or a variable assigned from a temporary directory call on the same or an earlier line of the file: that is a fixture changelog the test builds, not the repository's (TC-022, #255 TC-033 to TC-036). A variable is a temporary-directory variable when the right-hand side of `[const|let|var] <name> =` contains `mkdtemp(` or `mkdtempSync(` anywhere: `const dir = mkdtempSync(...)`, `await fs.mkdtemp(...)`, the wrapped `const dir = realpathSync(mkdtempSync(join(tmpdir(), 'x-')))`, and the separately assigned `let dir;` ... `dir = mkdtempSync(...)` (bare `<name> =`, declared or not). Only from the assigning line onwards (an assignment after the read does not count); a reassignment to something else later does not undo it (documented limit, pinned by #255 TC-043: the file passes). Any other first argument, a literal or a `new URL(...)` path is recorded (TC-019, `join(root, 'CHANGELOG.md')` is refused, even with a temporary directory inside the `new URL(...)`). An `import` of `mkdtempSync` or `tmpdir` changes nothing: an import line has no `<name> =`. A temporary directory in another file never counts (state per file).
   - The assignment line is recorded and skipped by the other patterns; it is never reported itself.

Known limit, stated so nobody relies on more: the guard is line-based. A read whose single statement spans several lines, a heading pattern built in a variable, and a changelog text passed through a function or another file are not seen. A changelog text read into a variable and split on a later line in the same file is seen (#216). The guard catches the forms agents write; review catches the rest. The header comment of `tests/changelog-guard.sh` and the paragraph of `functional.md` say the same (TC-031).

Concurrency, errors: none (single pass, no shared state). A file that cannot be read is reported as `<dir>/<file>:0: cannot be read` and fails the guard.

Implementation notes: one `awk` program over all files, `FILENAME`/`FNR` for the report; bash 4 only; shellcheck-clean (`tests/run.sh` lints `tests/*.sh`). #216 change, in the `.mjs` branch only: arrays `tname[]` (changelog text variables, `ntext` count) and `tmpv[]` (temporary directory variables, `ntmp` count), reset at `FNR == 1`. Per line, in order: record `<name>` of `const|let|var <name> = [await] [x.]mkdtemp[Sync](` in `tmpv[]` (an `import` line holds no such assignment); if the line has `readFileSync\(` and `CHANGELOG\.md`, a `const|let|var <name> =` and no split, record the name (unless the path is `[path.]join(`/`resolve(` whose first argument is `tmpdir()` or a `tmpv[]` name) and `next`; compute `named = /CHANGELOG\.md/ || (^|[^A-Za-z0-9_$.])<tname>\.split\(/\^## ` for any recorded name; run the existing indexed-split and split-variable blocks under `named` instead of `/CHANGELOG\.md/`; then the existing variable-use loop. No change to the `.sh` branch, the output format or the exit status.

### `tests/run.sh`

- After the loop over the listed tests and before the supervisor line, add `echo "== changelog guard"; bash tests/changelog-guard.sh || rc=1`. It scans the `tests/` folder by glob, so a new test file is covered without being listed (TC-011). A failure sets `rc` and the other tests still run.
- Add `tests/changelog-checks.test.sh` to the listed tests, and skip it when `FACTORY_NESTED_RUN=1` is set (the new test runs `tests/run.sh` on a copy in TC-010 and TC-011; without the variable the copy would run the test again, endlessly). `run.sh` does not otherwise read the variable; the new test sets it for its nested runs.
- `bash -n` and shellcheck already cover `tests/*.sh`, so `changelog-guard.sh` is checked.

### Existing checks

Read in full in this change, none rewritten (TC-014): `static.test.sh` (0.10.0 via `changelog_section`, 0.11.0, 0.11.2, above 1.0.0, 1.2.0; the `before hook` check searches the whole file), `supervisor-priority.test.sh` (above 0.11.2), `ai-requests.test.sh` (above 0.15.1, 1.2.0, 1.2.4; `release_problems` reads 1.2.2 from a text it is given), `launch-without-label.test.sh` (above 0.16.0), `log-groups.test.sh` (0.9.0), `progress-comment.test.sh` (0.11.0), `run-summary.test.sh` (0.15.0), `priority-migration-docs.test.sh` (1.2.5), `testing-rules.test.sh` (`changelog_entry`, whole file). #76's check (`static.test.sh`, `changelog_section CHANGELOG.md 0.11.2`) already reads `## 0.11.2`; nothing to change.

### Documentation

- `changelog.d/129.md`: first line `Step: patch`, then a `### Changes` entry: changelog checks read the section of their own version, and the offline tests (`tests/changelog-guard.sh`, run by `tests/run.sh`) refuse a check that reads the topmost section, naming file and line. The entry contains the words `topmost` and `own version`. `bash tools/release.sh check changelog.d/129.md` passes.
- `CHANGELOG.md` and `core/VERSION` are unchanged by this change: the daily release turns the fragment into the changelog entry and sets the version (`docs/RELEASING.md`).
- No other document changes. Manual follow-ups: none.

## Files to change

| File | Change |
|---|---|
| `tests/changelog-guard.sh` | new: the guard |
| `tests/run.sh` | run the guard; list the new test; honour `FACTORY_NESTED_RUN` |
| `tests/changelog-checks.test.sh` | new: tests of the guard and of the repository's checks |
| `changelog.d/129.md` | new: the release fragment; `CHANGELOG.md` and `core/VERSION` stay unchanged |

## Test files per test case

All in `tests/changelog-checks.test.sh` (offline, bash, fixtures in a `mktemp -d` folder, literal expected values; the file writes its fixtures with heredocs so the guard does not flag it):

| TC | How |
|---|---|
| TC-001, TC-002, TC-003 | fixture `tests/` folders, run the guard, check status and `file:line` in the output |
| TC-004, TC-005, TC-006, TC-007, TC-013 | fixture folders, status 0 and empty output |
| TC-008 | the guard on the real `tests/` |
| TC-009 | extract `changelog_section` from `tests/static.test.sh` (awk from its definition line to the closing `}`), source it, run it on copies of `CHANGELOG.md` with sections added on top, apply #76's grep |
| TC-010, TC-011 | copies of the repository, `FACTORY_NESTED_RUN=1 bash tests/run.sh` in each. The two copies of TC-010 run only the test files that name the changelog (placeholders stand for the others) and run side by side, and `tests/test-issues.test.sh` skips its own suite runs there: with every test file, one after the other, they took 40 of the suite's 60 minutes |
| TC-012 | whole-file search of the fragment `changelog.d/129.md` for `topmost` and `own version` |
| TC-014 | `grep -F` of each literal version in each named file; no `n == 1` outside guard fixtures |

| ID | Requirement | Realised by |
|---|---|---|
| TS-CLCHECK-001 | FR-CLCHECK-001, 002, 003 | existing checks kept as they are; pinned by TC-009, TC-010, TC-014 |
| TS-CLCHECK-002 | FR-CLCHECK-004, 005 | `tests/changelog-guard.sh` patterns and report; `file:line` output |
| TS-CLCHECK-003 | FR-CLCHECK-004, 006 | `run.sh` runs the guard over the `tests/` glob; the repository passes |
| TS-CLCHECK-004 | FR-CLCHECK-007 | patterns match counters and positions only; fixture paths and heredocs skipped |
| TS-CLCHECK-005 | FR-CLCHECK-008 | fragment `changelog.d/129.md`; the change leaves `CHANGELOG.md` and `core/VERSION` unchanged |

## Documentation fix of #217 (FR-CLCHECK-008, FR-CLCHECK-012)

This specification described a release entry written by hand; the change ships the fragment instead. Test cases: `docs/changes/2026-12-25-0217-issue-217-127-129-changelog-checks-technical-spec/testcases.md`, all in `tests/changelog-checks.test.sh` (whole-file searches and `tools/release.sh check`, offline). Their TC numbers are those of that file, not the #129 ones above.

| TC (#217) | How |
|---|---|
| TC-001, TC-003 | read `changelog.d/129.md` and `docs/RELEASING.md`; run `bash tools/release.sh check changelog.d/129.md` |
| TC-002 | `git diff --name-only main...HEAD` lists neither `CHANGELOG.md` nor `core/VERSION`; skipped when `main` is unavailable |
| TC-004, TC-005, TC-006, TC-007 | `grep`/`awk` extracts of this file (tier row, Documentation section, Files to change, TS row) and of `functional.md` |

| ID | Requirement | Realised by |
|---|---|---|
| TS-CLCHECK-009 | FR-CLCHECK-012 | this file names `changelog.d/129.md` in its four places and contains no release number of the change |

Files to change for #217: this file only (plus the fragment and the test above, already covered). Tiers: bash tests and documentation only; supervisor, prompts, persistence not affected. Refactoring: none.

Refactoring: none.

## #230: checks that pipe the changelog into `grep -q`

Test cases: `docs/changes/2026-12-25-1841-issue-230-tests-fail-on-main-blocks-216/testcases.md` (TC-001 to TC-008, numbered within that change). Realises FR-CLCHECK-009, 010, 011 and UC-CLCHECK-003.

### Cause

`tests/merge-update-docs.test.sh` (TC-024, TC-029), `tests/base-merge-docs.test.sh` and `tests/run-time-limit.test.sh` run `cat CHANGELOG.md changelog.d/*.md [| sed …] | grep -qF[x] …` under `set -o pipefail`. `grep -q` exits at its first match; when that match is near the top of a long `CHANGELOG.md` (the sentence of #225 is on line 14 since v1.5.0), `cat` or `sed` is still writing, dies of SIGPIPE, and `pipefail` turns the found line into a failed pipeline. The result depends on file size and timing, so it appeared only once the changelog grew. The changelog text and the checks' assertions are right; only the way they are read is wrong.

### Design

No pipe feeds an early-exiting reader. In each of the four checks the text is read into a variable first, then searched with a here-string:

```bash
text=$(awk 1 CHANGELOG.md changelog.d/*.md 2>/dev/null || true)
grep -qF -- "$SENTENCE" <<<"$text" || p="neither CHANGELOG.md nor a changelog.d/ fragment holds: $SENTENCE"
```

- The writer is the shell itself (a here-string, not a pipe from another process), so `grep -q` closing early cannot kill a producer and `pipefail` sees no failure.
- `awk 1` prints every file with a final newline, so a last line without a newline does not fuse with the first line of the next fragment (`cat` would). A glob that matches no fragment makes awk report an error on stderr (discarded) and still read `CHANGELOG.md`; `|| true` keeps `set -e` quiet.
- TC-029 keeps its normalisation: `sed -E 's/^[[:space:]]*[-*][[:space:]]+//; s/[[:space:]]+$//' <<<"$text"` goes into a second variable, then `grep -qxF -- "$SENTENCE225" <<<"$normalised"`. Still a whole-line match (`-x`), so a longer line does not satisfy it.
- Sentences, messages and test names stay byte for byte as they are (FR-CLCHECK-010). No `grep -q` is removed from a pipe by dropping `-q`: the variable form keeps the quiet match and costs no output.
- The other `| grep -q` lines of `tests/` (`ai-requests.test.sh:181, 1385`, `progress-comment.test.sh:392, 396`) read small strings the test built, not the changelog; not touched. `tests/changelog-checks.test.sh` line 211 (`grep -iE … CHANGELOG.md | grep -qi duration`) feeds `grep -q` from a `grep` that is read whole in that pipeline's first stage on a short result; unchanged, as the cause needs a producer larger than the pipe buffer still writing, and a filtered `grep` output of a few lines is not. Review confirms this.
- TC-010 of `tests/changelog-checks.test.sh` needs no change: it fails only because its nested `tests/run.sh` runs TC-029.

Concurrency, errors, compatibility: none beyond the above; bash 4 only; shellcheck-clean (`tests/run.sh` lints `tests/*.sh`). Persistence, migrations, API, supervisor, prompts: not affected. No hard-to-undo change.

### Files to change

| File | Change |
|---|---|
| `tests/merge-update-docs.test.sh` | TC-024 and TC-029 read through a variable and a here-string |
| `tests/base-merge-docs.test.sh` | its changelog check, same way |
| `tests/run-time-limit.test.sh` | its changelog check, same way |
| `tests/changelog-checks.test.sh` | new cases TC-001 to TC-005 and TC-007 of #230 (named `#230 TC-nnn …`), built on `repo_copy` with a long generated `CHANGELOG.md` of at least 20000 lines |
| `changelog.d/230.md` | new patch fragment, one sentence in the format of the other fragments |

`CHANGELOG.md` and the existing fragments are not edited. Manual follow-ups: none.

### Test files per test case (#230)

| TC | Test file and how |
|---|---|
| TC-001 to TC-005 | `tests/changelog-checks.test.sh`: copy, replace `CHANGELOG.md` and `changelog.d/` with the fixture of the case, run the real test file, grep its output for the `ok`/`FAIL` line of the check; literal expected lines |
| TC-006 | `tests/run.sh` itself (the whole suite) plus the TC-010 cases already in `tests/changelog-checks.test.sh` |
| TC-007 | `tests/changelog-checks.test.sh`: `grep -F` of each literal sentence and test name in the three files |
| TC-008 | `tests/changelog-checks.test.sh`: the fragment exists, its format and bump level pass the release checks of `tests/run.sh`, it holds the sentence; no second `changelog.d/230*.md` |

| ID | Requirement | Realised by |
|---|---|---|
| TS-CLCHECK-006 | FR-CLCHECK-009 | the four changelog reads use a variable and a here-string; `awk 1` joins the files |
| TS-CLCHECK-007 | FR-CLCHECK-010 | assertions, sentences and names unchanged; whole suite passes (TC-006, TC-007) |
| TS-CLCHECK-008 | FR-CLCHECK-011 | `changelog.d/230.md`, patch |

## Change #216: a Node topmost read split over two statements

Functional: FR-CLCHECK-013, FR-CLCHECK-014, UC-CLCHECK-005. Test cases: `docs/changes/2026-12-25-0539-issue-216-127-129-changelog-guard-catch-a-node-to/testcases.md` (TC-015 to TC-032). Pattern 6 above is the design. Tiers: bash tests/guard only; supervisor, prompts, skills, persistence, API: not affected. No migration, nothing stored.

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
| TS-CLCHECK-010 | FR-CLCHECK-013 | pattern 6: recorded changelog text variables; split patterns applied to `<name>.split(/^## /…)` lines |
| TS-CLCHECK-011 | FR-CLCHECK-014 | repository passes (TC-028/029); limit paragraphs narrowed; `changelog.d/216.md` |

Refactoring: none.

## Change #255: more temporary-directory forms in a Node fixture read

Functional: FR-CLCHECK-015, 016, 017, UC-CLCHECK-006. Test cases: `docs/changes/2026-12-30-0859-issue-255-129-216-changelog-guard-recognise-more/testcases.md` (TC-033 to TC-049, numbered after TC-032 of #216). Pattern 6, third bullet, is the design. Tiers: bash tests/guard only; supervisor, prompts, skills, persistence, API: not affected. No migration, nothing stored. Refactoring: none.

Implementation, `.mjs` branch of `tests/changelog-guard.sh` only:

- Recording `tmpv[]`: replace the `mkdtemp` match by `match($0, /(^|[^A-Za-z0-9_$.])((const|let|var) +)?[A-Za-z_][A-Za-z0-9_]* *=[^=>][^;]*mkdtemp(Sync)?\(/)`; the name is the identifier before the first `=` of the match (strip the boundary character, the keyword and ` *=.*`). `=[^=>]` keeps `==`, `===` and `=>` out; the boundary keeps `obj.dir = ...` out; `[^;]*` stops the right-hand side at the end of its statement, so in `const root = process.cwd(); const tmp = mkdtempSync(...)` only `tmp` is recorded. Documented limit: when one statement holds several assignments (`let root = here, dir = mkdtempSync(...)`), the name is that of the leftmost one.
- `tmpread()`: the `tmpdir()` alternative becomes `(os\.)?tmpdir\(\)`; the prefix accepts `(path\.)?(join|resolve)` as now (all four path functions). The recording runs before the changelog read check on the same line, so a read and its directory on one line are handled.
- Order, per-file reset (`FNR == 1`), output, exit status and the `.sh` branch: unchanged.
- Header comment of `tests/changelog-guard.sh`: names the temporary-directory forms (`mkdtemp`/`mkdtempSync` wrapped or assigned on a separate line, `tmpdir()`/`os.tmpdir()`) (TC-048). `changelog.d/255.md`: `Step: patch`, `### Changes` entry naming the changelog guard, temporary directory and `mkdtempSync` (TC-049).

| File | Change |
|---|---|
| `tests/changelog-guard.sh` | the two changes above; header comment |
| `tests/changelog-checks.test.sh` | TC-033 to TC-049: fixture folders by heredoc, the guard run on each with literal expected output; TC-045 on the real `tests/`; TC-046, TC-047 on a copy of the repository without `.git` with `FACTORY_NESTED_RUN=1 bash tests/run.sh`; TC-048, TC-049 whole-file searches |
| `docs/specifications/changelog-checks/technical.md` | pattern 6 and this section (TC-048) |
| `changelog.d/255.md` | new patch fragment |

Risk: a false negative hides a repository read in a test (an assignment from a call that merely contains `mkdtemp(`); a false positive blocks CI. Mitigated by TC-037 to TC-041 and the whole-suite cases TC-045 to TC-047. Manual follow-ups: none (all files are within the editable paths).

| ID | Requirement | Realised by |
|---|---|---|
| TS-CLCHECK-012 | FR-CLCHECK-015 | `tmpv[]` recorded from any `[const\|let\|var] <name> = ...mkdtemp(Sync)?(`; `tmpread` accepts `(os.)?tmpdir()` |
| TS-CLCHECK-013 | FR-CLCHECK-016 | other first arguments, `new URL(...)`, imports, assignments after the read and other files are not exempt |
| TS-CLCHECK-014 | FR-CLCHECK-017 | repository passes (TC-045 to TC-047); header comment, pattern 6 and `changelog.d/255.md` |

## Change #256: regression tests for an `mkdtempSync` import before a repository read

Functional: FR-CLCHECK-016, 018, 019, UC-CLCHECK-007. Test cases: `docs/changes/2026-12-30-1436-issue-256-129-216-changelog-guard-regression-test/testcases.md` (TC-050 to TC-055, numbered after TC-049 of #255). They pin the last sentence of pattern 6, third bullet (an `import` changes nothing) and the refusal of a read through a variable that is not the temporary directory.

Tiers: bash tests only. Guard (`tests/changelog-guard.sh`), supervisor, prompts, skills, persistence, API: not affected (the guard already behaves as specified; the change only adds tests, so no production behaviour changes). No migration, nothing stored, no hard-to-undo step. Refactoring: none. Manual follow-ups: none.

Design: new cases in `tests/changelog-checks.test.sh`, using its existing helpers (`fx`, `exactly`, `guard`, `expect`) and the style of the #255 cases. Each fixture is written by heredoc into a fixture folder under the test's temporary directory, so the guard does not flag the test file itself (a heredoc body is skipped). Expected output is literal.

| TC | How |
|---|---|
| TC-050 | fixture `top.test.mjs` with the import line `import { mkdtempSync, readFileSync } from 'node:fs';`, `import { join } from 'node:path';`, `const root = process.cwd();`, the read `join(root, 'CHANGELOG.md')` and the split on line 5; guard exits 1, output exactly one line naming `:5:` |
| TC-051 | same plus an unused `const dir = mkdtempSync(join(tmpdir(), 'x-'));` before the read and `tmpdir` imported; split on its own line after the read; exit 1, one line naming the split line |
| TC-052 | run the TC-050 and TC-051 fixtures twice each; same one line and status 1; `expect` messages name the fixture and the output |
| TC-053 | control: TC-051 fixture with the read through `join(dir, 'CHANGELOG.md')`; exit 0, empty output |
| TC-054 | the guard on the real `tests/` (empty output, exit 0); the whole suite is `tests/run.sh` |
| TC-055 | the change's files are those of the commits whose message names `#256` (not the whole diff against `main`); every one is `tests/changelog-checks.test.sh`, `changelog.d/256.md` or under `docs/`, so `tests/changelog-guard.sh` is untouched; no such commit (other branches, after the merge) passes; while `changelog.d/256.md` exists its first line must be `Step: patch` |

| File | Change |
|---|---|
| `tests/changelog-checks.test.sh` | TC-050 to TC-055 |
| `changelog.d/256.md` | new fragment, `Step: patch`; the only file of the change outside `tests/changelog-checks.test.sh` and `docs/` |

The change leaves the `Step: patch` fragment `changelog.d/256.md` (FR-CLCHECK-019; the `green` gate requires one). Risk: if a case already fails, the guard has the false negative the issue describes; that is a finding for the verify stage, not a reason to change the guard in this change.

| ID | Requirement | Realised by |
|---|---|---|
| TS-CLCHECK-015 | FR-CLCHECK-016, 018 | TC-050 to TC-053 fixtures in `tests/changelog-checks.test.sh`; literal single-line expected output |
| TS-CLCHECK-016 | FR-CLCHECK-019 | the `Step: patch` fragment `changelog.d/256.md` is the only file outside `tests/changelog-checks.test.sh` and `docs/`; TC-055 selects the change's files by the commits whose message names `#256`; guard untouched (TC-054, TC-055) |

## Change #270: the #256 documents say the change leaves a fragment

Functional: FR-CLCHECK-019, FR-CLCHECK-020, UC-CLCHECK-008. Test cases: `docs/changes/2026-12-30-2109-issue-270-216-256-changelog-checks-spec-fr-clchec/testcases.md` (TC-056 to TC-064, numbered after TC-055). Tiers: documentation and one test file only; guard, supervisor, prompts, skills, persistence, API: not affected. No migration, nothing stored, no hard-to-undo step. Refactoring: none. Manual follow-ups: none.

Design: reword the places that deny #256 a fragment; add whole-file search cases to `tests/changelog-checks.test.sh`, in the style of the #217 cases (check that the file exists and is non-empty before a search for a forbidden phrase).

| File | Change |
|---|---|
| `docs/specifications/changelog-checks/technical.md` | the #256 section (done above): TC-055 row, the sentence after the Files to change table, TS-CLCHECK-016 |
| `docs/changes/2026-12-30-1436-issue-256-129-216-changelog-guard-regression-test/testcases.md` | TC-055 row and its coverage row (FR-CLCHECK-019): `changelog.d/256.md`, `Step: patch`, only file outside `tests/changelog-checks.test.sh` and `docs/`, selection by commits naming `#256` |
| `docs/specifications/changelog-checks/functional.md` | already says it (FR-CLCHECK-019, FR-CLCHECK-020, acceptance criteria); no change |
| `tests/changelog-checks.test.sh` | TC-056 to TC-063 |
| `changelog.d/270.md` | new fragment, `Step: patch`, `### Changes` entry naming the changelog-checks specification and #256 |

Note on the TC-063 scope: TC-063 selects the commits naming `#270` as TC-055 does for `#256`. The `tests/changelog-checks.test.sh` file is edited by the tests stage of this change, so it is allowed there; the documents-only rule applies to the commits that the implementation stage makes.

| TC | How |
|---|---|
| TC-056 | `grep -i` of the three phrases in `technical.md` and the #256 `testcases.md`, after checking each file is non-empty |
| TC-057, TC-058, TC-059 | extract the named row or sentence with `grep`/`awk`, then `grep -F` for `changelog.d/256.md`, `Step: patch`, `only`, `tests/changelog-checks.test.sh`, `docs/`, `#256`; one message per place |
| TC-060 | extract the FR-CLCHECK-019 line and the #256 acceptance line of `functional.md`; same searches; the denial wording is absent |
| TC-061 | `bash tests/changelog-checks.test.sh` (the existing TC-055 block) on the branch |
| TC-062 | read `changelog.d/270.md` (or a `CHANGELOG.md` release section); `bash tools/release.sh check changelog.d/270.md` |
| TC-063 | `git log --grep='#270'` file list, as TC-055 does for #256; passes when no commit matches |
| TC-064 | `tests/run.sh` |

| ID | Requirement | Realised by |
|---|---|---|
| TS-CLCHECK-017 | FR-CLCHECK-019, FR-CLCHECK-020 | the reworded rows above; whole-file search cases TC-056 to TC-060 |
| TS-CLCHECK-018 | FR-CLCHECK-020 | fragment `changelog.d/270.md`; documents-only commits (TC-062, TC-063) |

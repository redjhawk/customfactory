# Test issues: technical specification

Functional specification: [functional.md](functional.md). Issue #128 (part of #127). Test cases: `docs/changes/2026-12-21-2229-issue-128-127-give-every-factory-test-its-own-fak/testcases.md`.

## Tiers

- **Offline tests (`tests/`)**: affected. A shared helper, a guard script, a test file for both, and every test file that runs the factory on a literal issue.
- **Documentation**: affected. `README.md` section "Development", changelog fragment `changelog.d/128.md`.
- **Supervisor, bash scripts in `core/`, prompts, skills, templates, evals, installer**: not affected. No factory behaviour changes (functional.md, Exclusions).
- **Persistence, migrations, API contract, components**: not affected. One component, no contract file, nothing hard to undo.
- **Release**: the change is tests and documentation only: fragment `changelog.d/128.md` with `Step: patch`; `core/VERSION` and `CHANGELOG.md` stay (the daily release moves the fragment into `CHANGELOG.md`).

## Design

### The helper: `tests/fresh-issue.sh` (new)

Sourced by a test file (`source "$(dirname -- "${BASH_SOURCE[0]}")/fresh-issue.sh"`). It defines `fresh_issue`, which prints one positive whole number (`^[1-9][0-9]*$`) on stdout and returns 0.

- State is a directory of claims, not a shell variable, so requests made in `$( )` subshells, in background processes and in different test files stay distinct (TC-002, TC-004). `fresh_issue` tries `n = 1000 + (claims already in the directory), n + 1, ...` and claims the first for which an exclusive file creation `(set -C; : >"$FACTORY_TEST_ISSUES/$n")` succeeds; that creation is atomic (`O_EXCL`), so two concurrent callers never get the same number (a concurrent `mkdir` of one path was seen to succeed twice on the factory's runner). Starting at 1000 keeps fresh issues apart from the small numbers tests still use for other data (pull requests, run ids).
- `FACTORY_TEST_ISSUES` is the directory. `tests/run.sh` creates it (`mktemp -d`), exports it and removes it on exit, so every file of one suite run shares it (TC-003, FR-TESTISSUE-002). When the variable is unset at source time (a file run alone with `bash tests/<name>.test.sh`, TC-005), the helper creates its own `mktemp -d` and exports it, so the file's subprocesses share it; it removes that directory on exit through an `EXIT` trap, set only when the sourcing script has no `EXIT` trap of its own (`trap -p EXIT` empty), otherwise the small temporary directory stays in `$TMPDIR`.
- Callers take the number once (`ISSUE=$(fresh_issue)`) and use the variable for preparing the fake GitHub, every run (a run and its resumption), and the checks (FR-TESTISSUE-004). A scenario of an unknown issue takes a fresh one and does not prepare it (TC-007).
- A claim never expires inside one run; the range is unbounded, so there is no exhaustion case. An unwritable `FACTORY_TEST_ISSUES` makes `fresh_issue` print an error on stderr and return 1, so a test never gets a empty or repeated number.

### The guard: `tests/hand-picked-issues.sh [folder]` (new)

Not a test file: a script the suite runs, and a test file runs on throw-away folders. It scans `folder/*.test.sh` and `folder/*.test.mjs` (default `tests/` next to the script) line by line with one `grep -nE` and reports every line that matches, in file then line order, each once:

```
(^|[^[:alnum:]_./-])(run_factory|start|full_run|factory_run|run_issue)[[:space:]]+["']?[0-9]
(^|[^[:alnum:]_])(factory|FACTORY)["'}]?[[:space:]]+run[[:space:]]+["']?[0-9]
```

- Second pattern covers `factory run 7`, `.factory/core/bin/factory run 123` and `"$FACTORY" run 70` through its variant `"?[[:space:]]+run[[:space:]]+["']?[0-9]` after `factory` or a closing quote of a variable ending in `FACTORY"`: the code stage writes the exact expression and proves it with TC-011 to TC-019. Spaces or tabs between `run` and the number, and quotes around the number, are matched (TC-013).
- The helpers that run the factory are `run_factory` (`checks`, `log-groups`, `progress-comment`, `run-summary` test files), `start` (`checks.test.sh`, prepares and then runs a change on an issue), `full_run` (`ai-requests.test.sh`), `factory_run` (`launch-without-label.test.sh`) and `run_issue` (`components.test.sh`). TC-012 has one case per helper; the same helper with `"$ISSUE"` passes. A new helper that runs the factory is added to the first pattern by whoever adds it; the guard's own message and the README say so.
- Check titles, comments and `echo` messages are scanned like code (TC-015). `factory run abc`, `factory run ""` and `factory run` with nothing after it do not match (TC-017). A number elsewhere (dependency `#60`, queue fixture, pull request, run id, comment id, `sleep 30`, `--timeout 30`) does not follow `factory run` or a helper name directly, so it does not match (TC-018).
- A line is `file:line: text`. Output on failure: one entry per offender, then one sentence: `ask for a fresh issue: ISSUE=$(fresh_issue) (tests/fresh-issue.sh), and use "$ISSUE"`. Exit status 1. The same helper name `fresh_issue` appears in the README (TC-024).
- On success: exactly one line, `ok   no test picks its fake issue by hand`, exit 0 (TC-008, TC-019). An empty folder passes (TC-020). An unreadable file, or a folder that does not exist, fails with the file named on stderr and exit 1: the guard checks `[ -r ]` before scanning and never reports a pass for a file it could not read.
- The guard skips nothing by name: its own test file `tests/test-issues.test.sh` holds the offending literals only inside throw-away files it writes at run time (heredocs written to a temp dir from pieces, for example `printf 'factory %s %s' run 70`) so the guard run on `tests/` still passes.

### Existing tests

Each of the six files that run the factory on a literal number (`checks`, `e2e`, `launch-without-label`, `log-groups`, `progress-comment`, `run-summary`; 174 `factory run N` or helper-with-number lines before the change) sources the helper and replaces each literal by a variable named after its scenario (`ISSUE_STOP=$(fresh_issue)`), assigned once next to the scenario's preparation and used in every command, path, state read and check of that scenario. Check titles keep their words, with the number written as the variable (`"factory run $ISSUE refuses a draft"`) or removed. No scenario changes what it checks (FR-TESTISSUE-006).

- `e2e.test.sh`: scenarios 60 (#87 TC-034), 62, 61, 27, 24 and the others each take their own; the log dirs and file names that embed the number (`logs60`, `run60.log`) use the variable.
- `launch-without-label.test.sh`: `factory run 42` and `999` (unknown issue) become two fresh issues; the second is not prepared (TC-007).
- `checks.test.sh`: `start <n>`, `run_factory <n>`, `cdir`, `state` take the variable; `cdir` builds `issue-$1` from its argument as before.
- Literals that are not the issue of a run (a dependency `#N`, queue fixtures in `supervisor-priority.test.sh`, pull request `12`, run ids) stay (FR-TESTISSUE-009). `supervisor.test.mjs` has no `factory run <n>`; it is scanned and passes.
- Where a fixture file or a fake `gh` script keys data by issue number, the number is passed from the variable (environment or generated fixture), not left in the fixture.

The check count of each changed file stays what it was (TC-010). Because this stage has no shell, the counts are not listed here: the tests stage measures them on the base branch (`git show main:tests/<file>` and the count of `ok`/`check` calls through the test's own summary line) and writes them as literals in `tests/test-issues.test.sh`.

### The suite runner: `tests/run.sh` (edit)

- Creates `FACTORY_TEST_ISSUES=$(mktemp -d)`, exports it, removes it in an `EXIT` trap.
- Runs every `tests/*.test.sh` (so `tests/test-issues.test.sh` too) and runs the guard directly in its own step, `echo "== hand-picked issues"; bash tests/hand-picked-issues.sh || rc=1`, so a hand-picked number fails the whole suite and names itself (TC-021).
- Has no nested or reverse option: the test file never runs the whole suite (below), so the suite cannot recurse.
- `bash -n` and shellcheck loops already cover `tests/*.sh`, so the helper and the guard are linted.

### The test file: `tests/test-issues.test.sh` (new)

In the style of `tests/testing-rules.test.sh` (`check` helper, temp dirs, exit status). Guard cases write throw-away test files in a temp folder and run the guard on it. TC-021 and TC-009 run `tests/run.sh` in small copies of the repository (`tar` of the tracked files), never the whole suite, so the file takes about as long as the others: each copy keeps every file but the test files, apart from those named, plus two placeholder test files that pass. TC-021 plants `tests/zz-tmp.test.sh` in a copy with no other test file: the real `tests/` folder is never written, so the outer guard run never sees it. TC-009 and TC-010 run a copy with only `tests/checks.test.sh` and `tests/e2e.test.sh` (the files that shared issues) and a second copy of `checks.test.sh` named to sort after `e2e`, so one pass of the runner holds both orders. TC-022 to TC-024 read `README.md`, `CHANGELOG.md` with `changelog.d/*.md`, and the guard's message.

## Errors, concurrency, compatibility

- Concurrency: claims by atomic exclusive file creation; no lock file, no counter read-modify-write (TC-004).
- Failure of the helper: non-zero status and a message on stderr; callers that capture an empty value fail their own check, not silently.
- Compatibility: tests still run on bash 4. `fresh-issue.sh` uses no feature beyond `mkdir`, `mktemp`, arithmetic.
- The helper is new, so a project that installed the factory and copied nothing from `tests/` is unaffected (`install.sh` copies nothing from `tests/`).

## Files to change

- `tests/fresh-issue.sh` (new), `tests/hand-picked-issues.sh` (new), `tests/test-issues.test.sh` (new).
- `tests/run.sh`: variable, guard step.
- `tests/checks.test.sh`, `tests/e2e.test.sh`, `tests/launch-without-label.test.sh`, `tests/log-groups.test.sh`, `tests/progress-comment.test.sh`, `tests/run-summary.test.sh`: literal issues replaced.
- `README.md`: section "Development" gets a paragraph: a test gets its fake issue with `ISSUE=$(fresh_issue)` from `tests/fresh-issue.sh`, and a number written after `factory run` or a helper that runs the factory fails `tests/hand-picked-issues.sh`, which the offline tests run.
- `changelog.d/128.md`: `Step: patch`; entry: tests get fresh fake issues (#127, #128), hand-picked numbers fail the offline tests. TC-023 reads `CHANGELOG.md` and `changelog.d/*.md` together.

## Technical IDs

| TS | Maps to | Content |
|---|---|---|
| TS-TESTISSUE-001 | FR-TESTISSUE-001, 003 | `fresh_issue` in `tests/fresh-issue.sh`; own directory when run alone |
| TS-TESTISSUE-002 | FR-TESTISSUE-002 | `FACTORY_TEST_ISSUES` created by `tests/run.sh`; atomic exclusive-creation claims |
| TS-TESTISSUE-003 | FR-TESTISSUE-004, 005, 006 | Six test files take `ISSUE=$(fresh_issue)` once per scenario |
| TS-TESTISSUE-004 | FR-TESTISSUE-007, 009 | Guard patterns in `tests/hand-picked-issues.sh` |
| TS-TESTISSUE-005 | FR-TESTISSUE-007, 008 | Guard output and exit status; guard step in `tests/run.sh` |
| TS-TESTISSUE-006 | FR-TESTISSUE-010, 011 | README section and changelog fragment |

## Test files per test case

| TC | File |
|---|---|
| TC-001 to TC-005 | `tests/test-issues.test.sh` (helper sourced from throw-away scripts) |
| TC-006, TC-007 | `tests/test-issues.test.sh` (a minimal fake GitHub scenario built there); the migrated `tests/e2e.test.sh` and `tests/launch-without-label.test.sh` scenarios exercise the same through their own checks |
| TC-008, TC-011 to TC-020 | `tests/test-issues.test.sh` |
| TC-009, TC-021 | `tests/test-issues.test.sh` (small copies of the repository, their `tests/run.sh`) |
| TC-010 | `tests/test-issues.test.sh` (`tests/checks.test.sh` before and after `tests/e2e.test.sh`; check counts as literals) |
| TC-022 to TC-024 | `tests/test-issues.test.sh` |

# Issue #255 [#129 › #216] Changelog guard: recognise more temporary-directory forms in Node fixture reads

**Problem.** `tests/changelog-guard.sh:52` records a temporary-directory variable only for `const|let|var <name> = [await] [x.]mkdtemp[Sync](`, and `tmpread` (line 29) only accepts a bare `tmpdir()`. A fixture read through `realpathSync(mkdtempSync(...))` (the form at `tests/supervisor.test.mjs:396`), through a variable assigned on a separate line (`dir = mkdtempSync(...)`) or through `join(os.tmpdir(), ...)` is recorded as a changelog text, and a later `text.split(/^## /m)[1]` is reported.

**Suggested work.** Record `<name>` whenever the right-hand side of `[const|let|var] <name> =` contains `mkdtemp(Sync)?\(`, declared or not, and accept `(os\.)?tmpdir\(\)` in `tmpread`. Keep an `import` line from counting. Add TC-022 variants (wrapped `realpathSync(mkdtempSync(...))`, an assignment on a separate line, `os.tmpdir()`) to `tests/changelog-checks.test.sh`, and update pattern 6 in `docs/specifications/changelog-checks/technical.md:43`.

**If left as is:** A future Node test that builds its own fixture CHANGELOG.md in `realpathSync(mkdtempSync(...))`, in a `let dir; beforeEach(() => { dir = mkdtempSync(...) })` directory or under `join(os.tmpdir(), ...)`, and reads its topmost section is reported as reading the repository changelog. The whole offline suite then fails on a fixture that functional.md leaves out of scope.

Part of #216. From review finding R2-01 on #228 (`docs/changes/2026-12-25-0539-issue-216-127-129-changelog-guard-catch-a-node-to/followups.md`).

## Comments by trusted authors


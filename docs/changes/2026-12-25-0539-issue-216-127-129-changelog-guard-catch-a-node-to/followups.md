# Follow-ups of #216

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem.** The TC-031 block in `tests/changelog-checks.test.sh:705-724` matches exact phra

**Problem.** The TC-031 block in `tests/changelog-checks.test.sh:705-724` matches exact phrases ('not seen', 'single statement', 'heading pattern', 'another file'), so rephrasing the guard header or the specs breaks it.

**Suggested work.** Loosen the matching, for example to a single marker per limit item, or rely on the behavioural cases (TC-025) for the limits that can be exercised.

## R1-03 Problem.** `tests/changelog-guard.sh:42-68`: the variable-name extraction (`substr`/`sub`)

**Problem.** `tests/changelog-guard.sh:42-68`: the variable-name extraction (`substr`/`sub`) is duplicated, and the names `tmpseen` and `tname` say little.

**Suggested work.** Extract an awk function (e.g. `varname()`) used by both branches, and rename to `fixture_seen` / `text_vars`.

## R2-01 Changelog guard: recognise more temporary-directory forms in Node fixture reads

Issue: https://github.com/redjhawk/customfactory/issues/255

**Problem.** `tests/changelog-guard.sh:52` records a temporary-directory variable only for `const|let|var <name> = [await] [x.]mkdtemp[Sync](`, and `tmpread` (line 29) only accepts a bare `tmpdir()`. A fixture read through `realpathSync(mkdtempSync(...))` (the form at `tests/supervisor.test.mjs:396`), through a variable assigned on a separate line (`dir = mkdtempSync(...)`) or through `join(os.tmpdir(), ...)` is recorded as a changelog text, and a later `text.split(/^## /m)[1]` is reported.

**Suggested work.** Record `<name>` whenever the right-hand side of `[const|let|var] <name> =` contains `mkdtemp(Sync)?\(`, declared or not, and accept `(os\.)?tmpdir\(\)` in `tmpread`. Keep an `import` line from counting. Add TC-022 variants (wrapped `realpathSync(mkdtempSync(...))`, an assignment on a separate line, `os.tmpdir()`) to `tests/changelog-checks.test.sh`, and update pattern 6 in `docs/specifications/changelog-checks/technical.md:43`.

**If left as is:** A future Node test that builds its own fixture CHANGELOG.md in `realpathSync(mkdtempSync(...))`, in a `let dir; beforeEach(() => { dir = mkdtempSync(...) })` directory or under `join(os.tmpdir(), ...)`, and reads its topmost section is reported as reading the repository changelog. The whole offline suite then fails on a fixture that functional.md leaves out of scope.

## R2-02 Changelog guard: regression test for an mkdtempSync import before a repository changelog r

Issue: https://github.com/redjhawk/customfactory/issues/256

**Problem.** `tests/changelog-checks.test.sh` has no fixture where `import { mkdtempSync, readFileSync } from 'node:fs';` is followed by `const text = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');` and `text.split(/^## /m)[1]`. The rule in the last sentence of pattern 6 (`docs/specifications/changelog-checks/technical.md:43`, an `import` changes nothing) is untested.

**Suggested work.** Add a TC-019 variant with that import header that expects the guard to fail and name the split line. Also add one where `const dir = mkdtempSync(...)` appears but the read uses `join(root, ...)`, which must still be refused.

**If left as is:** If the temporary-directory detection is widened again (for example by the R2-01 follow-up), the R1-01 false negative can come back without any test failing. An import line naming `mkdtempSync` would then exempt real topmost reads of the repository changelog.

## R2-03 Problem.** `tests/changelog-guard.sh:53-54, 61-62, 74-75` repeat the variable-name extract

**Problem.** `tests/changelog-guard.sh:53-54, 61-62, 74-75` repeat the variable-name extraction (`substr($0, RSTART, RLENGTH)`, then the two `sub` calls).

**Suggested work.** Move it into one awk function (e.g. `varname()`) called from the three places. This can be done together with the R1-03 note.

## R3-01 Problem:** the TC-002 skip message in `tests/changelog-checks.test.sh:778` says 'the branc

**Problem:** the TC-002 skip message in `tests/changelog-checks.test.sh:778` says 'the branch main is not available', but the base is origin/main or main (lines 771-773).

**Suggested work:** reword to 'skipped: neither origin/main nor main is available (shallow clone)'.

# Issue #256 [#129 › #216] Changelog guard: regression test for an mkdtempSync import before a repository changelog r

**Problem.** `tests/changelog-checks.test.sh` has no fixture where `import { mkdtempSync, readFileSync } from 'node:fs';` is followed by `const text = readFileSync(join(root, 'CHANGELOG.md'), 'utf8');` and `text.split(/^## /m)[1]`. The rule in the last sentence of pattern 6 (`docs/specifications/changelog-checks/technical.md:43`, an `import` changes nothing) is untested.

**Suggested work.** Add a TC-019 variant with that import header that expects the guard to fail and name the split line. Also add one where `const dir = mkdtempSync(...)` appears but the read uses `join(root, ...)`, which must still be refused.

**If left as is:** If the temporary-directory detection is widened again (for example by the R2-01 follow-up), the R1-01 false negative can come back without any test failing. An import line naming `mkdtempSync` would then exempt real topmost reads of the repository changelog.

Part of #216. From review finding R2-02 on #228 (`docs/changes/2026-12-25-0539-issue-216-127-129-changelog-guard-catch-a-node-to/followups.md`).

## Comments by trusted authors


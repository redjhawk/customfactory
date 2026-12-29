# Issue #216 [#127 › #129] Changelog guard: catch a Node topmost read split over two statements

**Problem:** in `.mjs` files, `tests/changelog-guard.sh:41-56` tracks split variables only on lines that name `CHANGELOG.md`. `const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');` then `const top = text.split(/^## /m)[1];` is not reported.

**Suggested work:** record identifiers assigned from a `readFileSync(...CHANGELOG.md...)` line and treat `<identifier>.split(/^## /...)` as naming the changelog, then apply the existing indexed-split and variable rules. Add a TC-002 fixture for it, and update the known-limit paragraph of `docs/specifications/changelog-checks/technical.md:33`.

**If left as is:** A Node changelog check that reads CHANGELOG.md into a variable and splits it on the next line by position passes the guard, so a topmost read of the most common Node form can be merged and break on the next release section.

Part of #129. From review finding R1-01 on #215 (`docs/changes/2026-12-22-0230-issue-129-127-check-each-version-s-own-changelog/followups.md`).

## Comments by trusted authors

### redjhawk at 2026-12-28T08:27:11Z

`main` is merged into the branch by hand: both sides' tests and documents are kept, with #216's identifiers renumbered where #230 and #217 had taken them (FR-CLCHECK-013 and 014, UC-CLCHECK-005), and the lock is recomputed. Continue with the implementation: fix the blocking finding R1-01.


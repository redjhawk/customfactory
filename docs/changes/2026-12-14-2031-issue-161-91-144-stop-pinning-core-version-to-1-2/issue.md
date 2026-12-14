# Issue #161 [#91 › #144] Stop pinning core/VERSION to 1.2.2 in the #144 test

**Problem:** `tests/ai-requests.test.sh:1209-1210` asserts `core/VERSION` is exactly `1.2.2`. Any later version bump breaks the suite without a regression.

**Suggested work:** replace the literal check with one that survives releases: assert `core/VERSION` is >= 1.2.2 (e.g. `sort -V`), or that the top `## X.Y.Z` heading in `CHANGELOG.md` equals `core/VERSION`. Keep the CHANGELOG 1.2.2 section check at lines 1203-1207, which already covers the release entry.

**If left as is:** The next release that bumps core/VERSION past 1.2.2 makes tests/run.sh fail on this line although nothing regressed, and because test files are locked for the developer, that release's pull request cannot pass until a tests stage edits it.

Part of #144. From review finding R1-01 on #160 (`docs/changes/2026-12-14-1919-issue-144-89-91-link-a-base-bug-to-its-ai-request/followups.md`).

## Comments by trusted authors


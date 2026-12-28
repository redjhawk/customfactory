# Issue #217 [#127 › #129] Changelog-checks technical spec: describe the changelog.d fragment, not a 1.3.2 bump

**Problem:** `docs/specifications/changelog-checks/technical.md` (lines 15, 51-52, 62, 84) says the change adds `## 1.3.2` to `CHANGELOG.md` and bumps `core/VERSION`; the change actually adds `changelog.d/129.md`.

**Suggested work:** change the Documentation tier row, the Documentation section, the Files to change row and TS-CLCHECK-005 to the `changelog.d/129.md` fragment, and drop the `core/VERSION` bump.

**If left as is:** The changelog-checks technical specification tells future readers and agents to edit CHANGELOG.md and bump core/VERSION directly, against the release rule of docs/RELEASING.md, which would collide with the daily release.

Part of #129. From review finding R1-02 on #215 (`docs/changes/2026-12-22-0230-issue-129-127-check-each-version-s-own-changelog/followups.md`).

## Comments by trusted authors

### redjhawk at 2026-12-28T07:24:31Z

The factory is now v1.6.0, which updates a ready branch from `main` before merging it. Continue with the merge.

### redjhawk at 2026-12-28T07:28:11Z

`main` is merged into the branch by hand. `tests/merge-update-docs.test.sh` keeps `main`'s version, which holds the same fix (#230); the documents keep both sides, with #217's identifiers renumbered where #230 had taken them (FR-CLCHECK-012, UC-CLCHECK-004, TS-CLCHECK-009). Continue with the merge.


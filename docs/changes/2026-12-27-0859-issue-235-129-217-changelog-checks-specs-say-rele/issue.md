# Issue #235 [#129 › #217] Changelog-checks specs: say release v1.5.0 consumed changelog.d/129.md

**Problem:** `docs/specifications/changelog-checks/functional.md:73` says `changelog.d/129.md` exists, and `technical.md:51` and the #217 table (`technical.md:92`) say `bash tools/release.sh check changelog.d/129.md` passes / is run. Release v1.5.0 consumed the fragment into the `## 1.5.0` section of `CHANGELOG.md`, so the file is gone and the command fails.

**Suggested work:** word the acceptance criterion like TC-001: '`changelog.d/129.md` holds the entry until the daily release turns it into a `CHANGELOG.md` section (1.5.0); the change itself adds no `CHANGELOG.md` section and does not modify `core/VERSION`.' In `technical.md`, add one sentence that v1.5.0 consumed the fragment and that the `release.sh check` runs only while the fragment exists. Keep `1.3.2` out of `technical.md` (TC-004 of #217).

**If left as is:** A reader or agent who follows the acceptance criterion (or the technical spec's present-tense `tools/release.sh check changelog.d/129.md`) recreates changelog.d/129.md, and the next daily release writes the #129 entry a second time into CHANGELOG.md.

Part of #217. From review finding R1-01 on #234 (`docs/changes/2026-12-25-0217-issue-217-127-129-changelog-checks-technical-spec/followups.md`).

## Comments by trusted authors


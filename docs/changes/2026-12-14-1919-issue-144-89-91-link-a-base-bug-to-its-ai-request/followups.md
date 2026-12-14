# Follow-ups of #144

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Stop pinning core/VERSION to 1.2.2 in the #144 test

Issue: https://github.com/redjhawk/customfactory/issues/161

**Problem:** `tests/ai-requests.test.sh:1209-1210` asserts `core/VERSION` is exactly `1.2.2`. Any later version bump breaks the suite without a regression.

**Suggested work:** replace the literal check with one that survives releases: assert `core/VERSION` is >= 1.2.2 (e.g. `sort -V`), or that the top `## X.Y.Z` heading in `CHANGELOG.md` equals `core/VERSION`. Keep the CHANGELOG 1.2.2 section check at lines 1203-1207, which already covers the release entry.

**If left as is:** The next release that bumps core/VERSION past 1.2.2 makes tests/run.sh fail on this line although nothing regressed, and because test files are locked for the developer, that release's pull request cannot pass until a tests stage edits it.

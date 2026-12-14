# Issue #144 [#89 › #91] Link a base bug to its AI request before adding the factory label

**Problem:** in `wait_for_base_fix` (`core/bin/factory.sh:654-655`), `finish_ai_request "$ai" "$bug"` runs after `gh issue edit "$bug" --add-label "$FACTORY_LABEL" … || die`. A failure there leaves the base bug unlinked forever, since the rerun reuses it and skips the creation branch.

**Suggested work:** call `finish_ai_request "$ai" "$bug"` right after the base bug is created, before the label edit that may die; update the order in `docs/specifications/ai-requests/technical.md` (Base bug section). Add a test where the label edit fails and the base bug is still a sub-issue of its AI request.

**If left as is:** When adding the factory label fails, the base bug is never made a sub-issue of its AI request, so the supervisor treats it as a loose issue: it is not ordered first (FR-AIREQ-011) and its AI request shows a `must` line with no work.

Part of #91. From review finding R1-02 on #142 (`docs/changes/2026-12-13-1309-issue-91-89-open-the-factory-s-own-work-as-ai-re/followups.md`).

## Comments by trusted authors


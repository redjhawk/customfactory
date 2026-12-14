# Issue #143 [#89 › #91] Reuse the AI request of a base bug whose creation failed

**Problem:** `wait_for_base_fix` (`core/bin/factory.sh:639-656`) opens the `priority:must` AI request, then the base bug. If the base bug cannot be created, the run dies and the AI request stays open with no work; the rerun finds no open `base-bug` and opens a second AI request.

**Suggested work:** before `open_ai_request must …`, reuse an open `type:ai-request` issue whose body carries `<!-- factory-priority: must -->` and no `Work: #` line, or record the AI request number in the change folder before creating the base bug (as `followups.md` does for follow-ups). Add a test that reruns after a failed base-bug creation and expects no second AI request.

**If left as is:** Every rerun after a failed base-bug creation opens one more `priority:must` AI request with no work, so the owner's queue fills with empty `must` requests that they have to close by hand, against FR-AIREQ-005.

Part of #91. From review finding R1-01 on #142 (`docs/changes/2026-12-13-1309-issue-91-89-open-the-factory-s-own-work-as-ai-re/followups.md`).

## Comments by trusted authors


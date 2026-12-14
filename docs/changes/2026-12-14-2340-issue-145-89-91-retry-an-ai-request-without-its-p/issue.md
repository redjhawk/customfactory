# Issue #145 [#89 › #91] Retry an AI request without its priority label only when the label is missing

**Problem:** `core/bin/lib.sh:528-529` retries `gh issue create` without `--label priority:$priority` whenever the first call fails, for any reason.

**Suggested work:** after `ensure_priority_label`, check that `priority:$priority` exists (`gh label list --search` or `gh api repos/{owner}/{repo}/labels/priority:$priority`) and call `gh issue create` once with the labels that exist. Add a test where the first create fails with the label present and expect no second create.

**If left as is:** A timeout or 5xx after GitHub created the issue makes the factory open a second AI request with no priority label; its work is then gated as `no priority` and the summary says `set by the owner` although the owner did nothing.

Part of #91. From review finding R1-03 on #142 (`docs/changes/2026-12-13-1309-issue-91-89-open-the-factory-s-own-work-as-ai-re/followups.md`).

## Comments by trusted authors


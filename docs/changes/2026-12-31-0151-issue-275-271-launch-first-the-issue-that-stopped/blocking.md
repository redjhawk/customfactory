# Blocking review findings (round 2)

## R2-01 [spec] `core/bin/supervisor.mjs:749`

Requirement (WORKFLOW.md, Awaited issues): "An issue in the factory that stopped issues wait for, a split issue included, does not count for its own request when the supervisor chooses the focus." The R1-01 fix now reads subIssues(n) for every issue in the factory that waits for nothing, before adding it to reachedInFactory (line 748, then 749). If that read throws, visit returns early, so a running issue that stopped issues wait for is left out of reachedInFactory and counts for its request's focus again; it also prints a new `awaited: #N not followed` line for an issue that round 1 ended the walk on without any read. Before this change such an issue was always in reachedInFactory. Suggested fix: add n to reachedInFactory when inFactory.has(n), before the try/catch around subIssues(n), so a failed read only stops the walk going past it. Not blocking: it only happens when a sub-issues read fails.

Triage: Confirmed in core/bin/supervisor.mjs:747-749: the walk calls subIssues(n) before `if (inFactory.has(n)) reachedInFactory.add(n)`, so when the read throws for an issue in the factory that stopped issues wait for, visit returns early and that issue is left out of reachedInFactory. It then counts for its own request's focus, which breaks the WORKFLOW.md rule this change adds (an issue in the factory that stopped issues wait for, a split issue included, does not count for its own request). Because this regression comes from the round 1 fix and needs only a one-line move, it blocks.


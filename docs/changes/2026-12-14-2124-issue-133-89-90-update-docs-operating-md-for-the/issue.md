# Issue #133 [#89 › #90] Update docs/OPERATING.md for the MoSCoW priority labels of requests

**Problem:** docs/OPERATING.md:13 still describes ordering by `priority:high`/`priority:low`. FR-QUEUEPRIO-018 (docs/specifications/supervisor-queue-priority/functional.md:94) requires the owner-facing page to describe the new rules, and requires no mention of the old labels.

**Work:** replace line 13 with the owner-facing version of the supervisor section of core/docs/WORKFLOW.md. It should cover: the four labels `priority:must|should|could|wont`, set only on requests (use cases inherit them); no priority means nothing launched; the queue order; the request in focus; `wont`; conflicting labels; `factory-hold` for one use case; and the summary reasons (`no priority`, `priority won't`, `conflicting priority labels`, `priority only applies to requests`). Then add `docs/OPERATING.md` to the TC-038 search in tests/supervisor-priority.test.sh:277 (see R1-02).

**If left as is:** From this release, an owner who follows docs/OPERATING.md labels requests `priority:high`/`priority:low`, which the supervisor ignores. That owner is not told that a request without `priority:must|should|could` launches nothing, so the factory stops launching that owner's use cases.

Part of #90. From review finding R1-01 on #132 (`docs/changes/2026-12-12-0859-issue-90-89-order-and-gate-the-supervisor-queue/followups.md`).

## Comments by trusted authors


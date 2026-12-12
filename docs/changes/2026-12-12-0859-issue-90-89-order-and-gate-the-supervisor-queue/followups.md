# Follow-ups of #90

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Update docs/OPERATING.md for the MoSCoW priority labels of requests

Issue: https://github.com/redjhawk/customfactory/issues/133

**Problem:** docs/OPERATING.md:13 still describes ordering by `priority:high`/`priority:low`. FR-QUEUEPRIO-018 (docs/specifications/supervisor-queue-priority/functional.md:94) requires the owner-facing page to describe the new rules, and requires no mention of the old labels.

**Work:** replace line 13 with the owner-facing version of the supervisor section of core/docs/WORKFLOW.md. It should cover: the four labels `priority:must|should|could|wont`, set only on requests (use cases inherit them); no priority means nothing launched; the queue order; the request in focus; `wont`; conflicting labels; `factory-hold` for one use case; and the summary reasons (`no priority`, `priority won't`, `conflicting priority labels`, `priority only applies to requests`). Then add `docs/OPERATING.md` to the TC-038 search in tests/supervisor-priority.test.sh:277 (see R1-02).

**If left as is:** From this release, an owner who follows docs/OPERATING.md labels requests `priority:high`/`priority:low`, which the supervisor ignores. That owner is not told that a request without `priority:must|should|could` launches nothing, so the factory stops launching that owner's use cases.

## R1-02 tests/supervisor-priority.test.sh:277 (TC-038): once docs/OPERATING.md is updated (follow-

tests/supervisor-priority.test.sh:277 (TC-038): once docs/OPERATING.md is updated (follow-up of R1-01), add `docs/OPERATING.md` to the searched paths so that TC-038 proves everything testcases.md:46 lists.

## R1-03 core/bin/supervisor.mjs:339 and :748-759: FR-QUEUEPRIO-005 asks for a `priority only appli

core/bin/supervisor.mjs:339 and :748-759: FR-QUEUEPRIO-005 asks for a `priority only applies to requests` note on any non-request issue with a priority label. Consider computing the notes over all listed issues (the candidates and the skipped issues of launchCandidates), or narrow the wording of FR-QUEUEPRIO-005 to the issues that reach the gate.

## R1-04 core/bin/supervisor.mjs:322: use `Object.hasOwn(PRIORITY_RANKS, level)` instead of `level

core/bin/supervisor.mjs:322: use `Object.hasOwn(PRIORITY_RANKS, level)` instead of `level in PRIORITY_RANKS`, so that `priority:constructor`, `priority:toString` and similar labels give `{ state: 'none', rank: null }`. A unit test for `priorityOf(['priority:constructor'])` could go with it.

## R1-05 core/bin/supervisor.mjs:400-401 (requestFocus): replace the reduce and its nested conditio

core/bin/supervisor.mjs:400-401 (requestFocus): replace the reduce and its nested condition with a small comparator `(a, b) => rankOfRequest(a) - rankOfRequest(b) || a - b` applied to a sorted copy, so that the rule 'highest priority, then lowest number' reads directly.

## R1-06 core/bin/supervisor.mjs:680 and :749-751: have requestLookup return `{ requestOf, labelsOf

core/bin/supervisor.mjs:680 and :749-751: have requestLookup return `{ requestOf, labelsOf }` instead of a function with a `.labels` property, and pass `requestLabels: labelsOf` to planQueue.

## R1-07 core/bin/supervisor.mjs:376 and :385: name the rank of issues of no request (for example `

core/bin/supervisor.mjs:376 and :385: name the rank of issues of no request (for example `const NO_REQUEST_RANK = Object.keys(PRIORITY_RANKS).length`), and derive the rank names by inverting PRIORITY_RANKS instead of relying on key order.

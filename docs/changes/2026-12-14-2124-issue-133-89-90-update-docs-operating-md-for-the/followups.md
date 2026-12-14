# Follow-ups of #133

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** no use case lists FR-QUEUEPRIO-019 in its Covers line.

**Problem:** no use case lists FR-QUEUEPRIO-019 in its Covers line.

**Work:** change `**Covers:** FR-QUEUEPRIO-018` to `**Covers:** FR-QUEUEPRIO-018, FR-QUEUEPRIO-019` in docs/use-cases/supervisor-queue-priority/UC-QUEUEPRIO-008-learn-the-priority-rules-from-the-operating-page.md:3, and update the index line at docs/use-cases/README.md:47 the same way.

## R1-03 Problem:** the TC-002 and TC-003 checks in tests/supervisor-priority.test.sh:540-547 match

**Problem:** the TC-002 and TC-003 checks in tests/supervisor-priority.test.sh:540-547 match parts of sentences (`inherit`, `keeps[^.]*focus` + `in the factory`), so rewording docs/OPERATING.md could fail them even when the meaning stays the same.

**Work:** when the page is next reworded, consider looser patterns. Keep the literal reason strings, which are a contract.

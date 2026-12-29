# UC-REQKEEP-006 Learn the `conflict` stop and the requirement check from the documentation

**Covers:** FR-REQKEEP-018, FR-REQKEEP-019, FR-REQKEEP-022

## Actor

Owner.

## Preconditions

- A run stopped with `factory:needs-input` and reason `conflict`, or the owner reads the documentation before a release.

## Main flow

1. The owner opens `docs/OPERATING.md` and finds the `conflict` row of the stop table: label `factory:needs-input`, what happened (a requirement contradicts a project rule; the report names both) and what to do (change the requirement or the rule, then comment).
2. The owner opens `core/docs/WORKFLOW.md` and finds `Category: conflict` among the blocked categories, with how it differs from `dependency` and the requirement check of the implement gate.
3. The owner reads the changelog of the next release: the developer builds every requirement, reports a contradiction as `conflict`, and the gate fails on a deleted or emptied requirement.

## Alternative and error flows

- **A1, the stop is a failed gate naming requirements:** `WORKFLOW.md` explains that the gate checks requirement lines.

## Postconditions

- The owner knows what to change and how `conflict` differs from `dependency`.

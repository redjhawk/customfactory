# UC-LOGGROUP-001: Read one stage of a run in the Actions log

**Covers:** FR-LOGGROUP-001, FR-LOGGROUP-002, FR-LOGGROUP-003, FR-LOGGROUP-007, FR-LOGGROUP-011

## Actor

Owner.

## Preconditions

- An issue is labelled for the factory and its run started in GitHub Actions.

## Main flow

1. The owner opens the run and its `Factory` step.
2. The log shows one collapsible group per stage attempt the run executed, in the order they ran, each named `<stage> · attempt <a> · round <r>`. A run from `spec` to `techspec` with every gate passing first time shows 4 groups: `spec · attempt 1 · round 1`, `usecases · attempt 1 · round 1`, `testcases · attempt 1 · round 1`, `techspec · attempt 1 · round 1`.
3. The owner expands the group of the stage they want.
4. The group holds that attempt's preparation, the project's hooks, the agent's output, and the gate and its result.
5. While the stage is still running, the owner sees its open group grow live.

## Alternative and error flows

- **2a. The run skips a stage** (`usecases` or `techspec` on a small change, `verify` when disabled, `split` with one component): the log has no group for it (see UC-LOGGROUP-003 for the line that says it is skipped).

## Postconditions

- The owner read one stage's output without scrolling through the other stages.

## Related

- Documentation of how to find a stage in the log: FR-LOGGROUP-013 (`core/docs/WORKFLOW.md`, `docs/OPERATING.md`).

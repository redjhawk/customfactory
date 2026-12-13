# Issue #88 [#85] Summarise the stages of a run in the Actions job summary

Part of #85

**Outcome**
The owner who opens a factory run in Actions sees on its summary page every stage that run executed, with its result and how long it took.

**Situation**
#87 builds the list of stages and their states. Durations are not shown anywhere today.

**Visible behavior**
- At the end of a run, its summary page holds a table: stage, attempt, round, result, duration, and a link to the stage's log.
- The progress comment of #87 shows each finished stage's duration too.
- A run that crashes still writes the table for the stages it reached.

**Decision rules**
1. Duration is wall-clock time from the start of the stage's agent to the end of its gate.
2. The table lists only stages this run executed. The comment keeps the whole change.

**Acceptance examples**
- A run doing tests (4 min) and implement (12 min, fails) → two rows: tests ✅ 4m, implement ❌ 12m.

**Feature path**
1. Let a factory run finish or stop → open the run's summary page → the stage table is there with durations and links.

**Out of scope**
- Cost per stage.

**Documentation**
- `core/docs/WORKFLOW.md` and `docs/OPERATING.md`: the job summary table and stage durations.
- `CHANGELOG.md` entry.

**Depends on**
- #87 Show the stages of a change in a progress comment on its issue



## Comments by trusted authors

### redjhawk at 2026-12-13T07:18:19Z

The cause is fixed on main: docs/*.md is now in FACTORY_CODE_PATHS (PR #131). Resume from implement on the updated base branch.

### redjhawk at 2026-12-13T07:42:17Z

Resolved the merge conflict with main on ai-dev/issue-88 (release renumbered 0.15.0). Resume the implementation: the only failing checks left are the two TC-025 lines in docs/OPERATING.md, which the developer can now edit.

### redjhawk at 2026-12-13T08:41:27Z

Restored the test files merged from main and relocked them in a commit with the factory's merge subject (c38e371), so the test reference now includes main's tests. Resume the implementation: the docs change is already on the branch.


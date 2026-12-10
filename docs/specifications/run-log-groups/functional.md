# A factory run's log is grouped by stage

## Purpose

All the stages of a factory run in GitHub Actions print into the single `Factory` step of the factory workflow, as one flat log. The owner who wants one stage's output (what the developer did in its second attempt, why a gate failed) scrolls through every other stage to find it. The factory must divide that log into one collapsible group per stage attempt, named so the owner finds a stage at a glance, live while the run goes on. A local run prints the same names as plain header lines. Dividing the log by stage is also what a later change (use case 2 of #85) needs to link each stage to its place in the log.

## Actors

- **Owner**: opens a factory run in GitHub Actions, or runs the factory locally, and reads its log.
- **Factory**: runs the stages of one issue and prints their output.

## Definitions

- **Stage group**: the part of a run's log that holds one attempt of one stage; in GitHub Actions a collapsible group of the `Factory` step, in a local run the lines after its header line.
- **Group name**: `<stage> · attempt <a> · round <r>` (the separator is a space, a middle dot `·` and a space), for example `implement · attempt 2 · round 1`.
  - `<stage>` is the stage's name as in the stage table of the workflow (`spec`, `usecases`, `testcases`, `techspec`, `split`, `tests`, `implement`, `verify`, `pr`, `review`, `triage`, `merge`).
  - `<a>` is the stage's attempt, counted from 1: for `spec`, `usecases`, `testcases`, `techspec` and `tests`, the attempt against the stage's gate (up to `FACTORY_STAGE_ATTEMPTS`); for `implement`, the attempt of the current round (up to `FACTORY_MAX_ATTEMPTS`, starting again at 1 each time the stage runs); every other stage runs once each time it is reached, as attempt 1 (a reviewer that runs again because it wrote no findings file stays inside the `review` group).
  - `<r>` is the round, counted from 1: round `N` is the work up to and including the `N`-th review and its triage. Every stage before the first review is in round 1; the first `review` and `triage` are round 1; work that goes back to an earlier stage after the triage of round `N` (or after the pull request's checks fail once round `N` is triaged) is in round `N + 1`.

## Scope

- Every run of the factory for one issue (`factory run`), in GitHub Actions and locally, from whichever stage it starts or resumes.

## Exclusions

- The issue comment and the links from it to each group (use case 2 of #85).
- The logs of the other workflows (supervisor, repair, tickets, update) and the per-agent log files the factory keeps.
- Nesting groups (a reviewer's group inside the `review` group): GitHub Actions shows one level.
- Changing what a stage, agent or gate prints, apart from the group markers and header lines.

## Behaviour

- In GitHub Actions, each stage attempt opens a group named with its group name just before the factory starts work on it, and the group closes when that attempt ends; the next attempt or stage opens its own group. Groups appear in the order the attempts ran.
- Everything the factory prints for an attempt falls inside its group: the stage's preparation (merging the base branch, resetting paths), the project's hooks for the stage, the agent's output, the gate and its result. When the gate fails, the gate failure is the last thing in the group.
- A retried attempt is a new group: a stage that fails its gate once and then passes shows two groups, attempt 1 and attempt 2.
- What the factory prints outside any stage attempt (the start of the run, a skipped stage, the line that says the run stops and why, the end of the run) appears outside any group, so nothing printed is lost and the reason a run stopped is visible without opening a group.
- The open group grows live while its stage runs, as the step's log does today.
- A stage the run skips (`usecases` or `techspec` on a small change, `verify` when disabled, `split` with one component) has no group.
- In a local run, each stage attempt starts with a header line `=== <group name> ===`; no GitHub Actions group marker appears in the output.

## Failure flows

- A run that stops inside a stage (a gate failing its last attempt, questions, a blocked report, a crash) closes the stage's group before it prints why it stopped; that stop line is outside the group.
- A run that stops with no stage attempt started (an unknown stage in `state.json`) prints no group.

## Requirements

- **FR-LOGGROUP-001**: In GitHub Actions, the `Factory` step's log holds one collapsible group per stage attempt the run executes, in the order they ran.
- **FR-LOGGROUP-002**: Each group is named `<stage> · attempt <a> · round <r>` as defined above.
- **FR-LOGGROUP-003**: A run from `spec` to `techspec`, each stage passing its gate on the first attempt, shows exactly 4 groups, in order: `spec · attempt 1 · round 1`, `usecases · attempt 1 · round 1`, `testcases · attempt 1 · round 1`, `techspec · attempt 1 · round 1`.
- **FR-LOGGROUP-004**: A stage that fails its gate once and then passes shows two groups of that stage, attempt 1 then attempt 2, in the same round.
- **FR-LOGGROUP-005**: An `implement` stage that needs several attempts shows one group per attempt; the attempt count starts at 1 again each time the stage runs.
- **FR-LOGGROUP-006**: The round in a group name is 1 for every stage up to and including the first `review` and `triage`, and `N + 1` for the stages that run after the triage of round `N`.
- **FR-LOGGROUP-007**: The stage's preparation, its hooks, its agent's output and its gate's output fall inside the group of the attempt they belong to.
- **FR-LOGGROUP-008**: When an attempt fails its gate, the gate failure line is the last line inside that attempt's group.
- **FR-LOGGROUP-009**: Every line the factory prints outside a stage attempt appears outside any group; no line the factory printed before this change is missing from the log.
- **FR-LOGGROUP-010**: When the run stops, the line that says why appears after the last group closes, outside any group.
- **FR-LOGGROUP-011**: A stage the run skips has no group.
- **FR-LOGGROUP-012**: In a local run, each stage attempt starts with the plain line `=== <group name> ===`, and the output carries no GitHub Actions workflow command for groups.
- **FR-LOGGROUP-013**: The workflow reference (`core/docs/WORKFLOW.md`) and `docs/OPERATING.md` describe how a run's log is grouped by stage and how to find a stage in it; `CHANGELOG.md` has an entry for the change.

## Acceptance criteria

- A run from `spec` to `techspec` → 4 groups in this order: spec, usecases, testcases, techspec, each `attempt 1 · round 1`.
- `tests` fails its gate once and then passes → two groups `tests · attempt 1 · round 1` and `tests · attempt 2 · round 1`; the first ends with the gate failure.
- After the triage of round 1 sends the change back to `implement`, which passes on its second attempt → groups `implement · attempt 1 · round 2` and `implement · attempt 2 · round 2`.
- A run on a small change shows no `usecases` or `techspec` group; the lines saying they are skipped are outside any group.
- A local run of the same stages prints `=== spec · attempt 1 · round 1 ===` and so on, one line per stage attempt, and no `::group::` or `::endgroup::` line.

# Environment base check

## Purpose

A base branch whose suite fails is fixed once, as a base bug, instead of stopping every issue that meets it as an environment problem and spending repairs on each. Today the factory checks the base branch only when a stage's `blocked.md` says `Category: base-branch`; an agent that describes the same failures as `Category: environment` stops the run `blocked-env`, the repair gives up, and the next issue stops the same way.

## Actors

- **Stage agent** (developer, test author, specification writer): writes `blocked.md` with `Category: environment`.
- **Factory run**: checks the base branch and decides the stop.
- **Supervisor**: repairs `blocked-env` stops and resumes issues waiting for a base bug when it is closed (unchanged).
- **Owner**: reads the stop comment and the base bug.

## Scope

- What a factory run does when a stage stops with `Category: environment`.
- The documentation of the `blocked.md` categories and a changelog fragment.

## Exclusions

- Fixing the base bug itself: the factory's normal flow for that issue.
- Detecting a red base branch before any issue runs.
- The base-bug flow (AI request with `priority:must`, first in the queue, one open base bug at a time, waiting issues resumed when it closes): unchanged, reused as it is (FR-AIREQ, FR-QUEUEPRIO).
- An `environment` report about a download: still treated as a `dependency` report, with no base check.
- The `base-branch` category: unchanged (a passing base check runs the stage again with that verdict).
- Any other category, or a `blocked.md` without a known category: unchanged.

## Behaviour

When a stage stops with a `blocked.md` whose category is `environment` (and the report is not about a download), the factory runs the **base check** before it decides the stop: the suite runs on the latest base branch, in a separate worktree, the same check as for a `base-branch` report. Its verdict, not the category, decides what follows.

### Success flows

1. **Base check fails** (the suite fails on the base branch too): the run stops as a base-bug wait, exactly as for a confirmed `base-branch` report. When no base bug is open, the factory opens one (the work of a new AI request with `priority:must`); when one is open, the issue waits for that one. The issue gets `factory:waiting`, and its stop comment names the base bug it waits for. No repair is started and none is counted.
2. **Base check passes** (the suite passes on the base branch): the run stops `blocked-env` with the label `factory:blocked`, as today, and the supervisor repairs it.
3. **The base bug is closed**: every issue waiting for it is resumed at its stage, as today.

### Failure flow

- **The base check cannot run** (the base branch's worktree cannot be prepared, or its setup fails): the run stops `blocked-env`, as today, and the supervisor repairs it; the run's log says the base check could not run.

## Input rules

- The category is read from the `Category:` line of `blocked.md`, case-insensitively, as for every other category.
- Suite of the base check: in a monorepo, the suite of the components the change is bound to; a change bound to no component yet (before `techspec`), or a repository without components, runs the whole suite.

## States

- Empty: no `blocked.md`: nothing changes.
- Loading: while the base check runs, the run's log shows that the factory is checking the base branch for an environment report.
- Error: see the failure flow.

## Requirements

- **FR-ENVBASE-001**: A stage that stops with `Category: environment`, not about a download, makes the factory run the base check before the run stops.
- **FR-ENVBASE-002**: When the base check fails, the issue stops with `factory:waiting` for a base bug: a new one when no base bug is open (the work of a new `priority:must` AI request), else the open one; the stop comment names that base bug and quotes the base branch's failing output.
- **FR-ENVBASE-003**: When the base check fails, no repair is started for that stop and no repair attempt is counted for the issue.
- **FR-ENVBASE-004**: While a base bug is open, a second issue whose environment report fails the base check waits for that same base bug; no second base bug is opened.
- **FR-ENVBASE-005**: When the base check passes, the run stops `blocked-env` with `factory:blocked`, as before this change, and the supervisor repairs it.
- **FR-ENVBASE-006**: When the base check cannot run, the run stops `blocked-env` with `factory:blocked`, and the run's log says that the base check could not run.
- **FR-ENVBASE-007**: In a monorepo, the base check of a change bound to components runs those components' suites; a change bound to no component, or a repository without components, runs the whole suite.
- **FR-ENVBASE-008**: An `environment` report about a download is still stopped as a `dependency` for the owner, without a base check.
- **FR-ENVBASE-009**: Reports with `Category: base-branch` and every other category behave as before this change.
- **FR-ENVBASE-010**: An issue waiting for a base bug after an environment report is resumed at its stage when that base bug is closed, as any issue waiting for a base bug.
- **FR-ENVBASE-011**: `core/docs/WORKFLOW.md`, where it lists the `blocked.md` categories, says that an `environment` report also runs the base check: failing there, the issue waits for a base bug; passing, it stops `blocked-env` for the supervisor's repair.
- **FR-ENVBASE-012**: A `changelog.d/` fragment says: "An environment stop whose cause also fails on the base branch opens a base bug instead of going to repair, so every issue of that component waits for one fix."

## Acceptance criteria

- An agent-component issue reports `environment`; the agent component's suite fails on `main` → a base bug is opened, the issue is `factory:waiting` for it, and no repair comment is posted (FR-ENVBASE-001, 002, 003, 007).
- A second agent-component issue reports `environment` while that base bug is open → it waits for the same base bug; no other base bug exists (FR-ENVBASE-004).
- A server-component issue reports `environment`; the server suite passes on `main` → the issue stops `blocked-env` and a repair starts (FR-ENVBASE-005, 007).
- An `environment` report that the worktree of `main` cannot check → `blocked-env`, and the log says the base check could not run (FR-ENVBASE-006).
- An `environment` report about a download → stopped as a `dependency` for the owner; the base branch is not checked (FR-ENVBASE-008).
- The base bug is closed → every issue waiting for it, including those stopped by an environment report, is resumed (FR-ENVBASE-010).

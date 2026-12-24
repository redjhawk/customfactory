# Repair within the issue's component, one-way fixes left to the owner

## Purpose

A repair fixes, on the base branch, the cause of a technical stop of an issue (a failed gate, a blocked environment, spent retries), merges the fix and relaunches the issue. In a monorepo (`FACTORY_COMPONENTS` declared) the repair today never takes the issue's component: it gets the default permissions (`src/**`, `tests/**`, no commands), so it cannot edit or test the component that broke and answers `cannot-fix` (seen twice in a monorepo, on a component's `agent/tests/run.sh`). And the repair merges every fix that passes the suite, even one the project reserves for a human through its one-way doors (`FACTORY_ONE_WAY_PATHS`, `FACTORY_ONE_WAY_PATTERN`). The owner should stop receiving fix recipes for technical stops: the repair fixes the issue's component itself, and still leaves every one-way change to the owner. Use case of #211 (issue #213).

## Actors

- **Owner**: configures components and one-way doors in `.factory/config.sh`; merges or closes the pull requests the factory leaves to a human; answers stops.
- **Supervisor**: starts repairs for technical stops and relaunches issues.
- **Repair**: the repair run (`factory repair`) and its agent.

## Definitions

- **Component of an issue**: the one component recorded for the issue on its work branch (`ai-dev/issue-<n>`) by its technical specification (see glossary).
- **Shared repair paths**: what a repair may edit whatever the component: `.factory/local/`, the documentation root, the API contract when one is configured, and its own context folder.
- **One-way repair**: a repair fix that contains a one-way change: a changed path matches `FACTORY_ONE_WAY_PATHS`, or its diff matches `FACTORY_ONE_WAY_PATTERN`, by the same rule as the factory's own pull requests (see glossary).

## Scope

- Which settings, edit permissions, commands and suite a repair uses, with and without components.
- What a repair does with a fix that passes its checks: merge, or leave to the owner.
- The relaunch of an issue once the owner merges a one-way repair.
- The *Supervisor and repair* section of `core/docs/WORKFLOW.md` and a changelog fragment.

## Exclusions

- A stop whose fix needs a dependency, CI or another sensitive file: still refused to the repair and left to the owner, as today.
- Detecting a base branch whose suite fails, and how the queue moves while an issue waits for the owner (sibling use cases of #211).
- The number of repairs per stage and round (at most 2) does not change.
- A flat configuration (no `FACTORY_COMPONENTS`) keeps its current permissions, commands and suite.

## Behaviour

### Component of the repair

- **FR-REPAIRCOMP-001**: With components declared, when the issue's work branch records exactly one component for the issue, the repair runs with that component's settings: its agent may edit that component's `FACTORY_CODE_PATHS` plus the shared repair paths, may run that component's `FACTORY_CODE_COMMANDS`, and is told that component's stack and test hint.
- **FR-REPAIRCOMP-002**: The repair's agent is never allowed to edit another component's code paths, nor to run another component's commands, nor the default paths (`src/**`, `tests/**`) unless the issue's component declares them.
- **FR-REPAIRCOMP-003**: With components declared, the repair's check of the fix runs the suite of the issue's component (its `project_tests`); the fix is merged only when that suite passes, as today with the whole suite.
- **FR-REPAIRCOMP-004**: With components declared, when the issue has no component recorded on its work branch (it stopped before the technical specification, or has no work branch), or records several components, or records a component that is no longer declared, the repair uses no component's settings: its agent may edit only the shared repair paths and may run no component's commands.
- **FR-REPAIRCOMP-005**: In the case of FR-REPAIRCOMP-004, the repair's run context tells the agent that no component is bound to the issue and which paths it may edit; when the fix needs a change outside those paths, the agent answers `cannot-fix` and its summary says that the fix is in component code (naming the files when it knows them). That summary appears in the give-up comment on the issue, as today.
- **FR-REPAIRCOMP-006**: In the case of FR-REPAIRCOMP-004, the check of the fix runs the suite of every declared component, in the order of `FACTORY_COMPONENTS`, each with its own settings; the fix is merged only when all of them pass. A failing suite is named in the check's output.
- **FR-REPAIRCOMP-007**: Without components declared, the repair's permissions, commands and suite are those of the flat configuration, as today.

### One-way fixes

- **FR-REPAIRCOMP-008**: A fix that passes the repair's checks and is a one-way repair is pushed and its pull request opened, but the factory does not merge it.
- **FR-REPAIRCOMP-009**: That pull request's description lists the one-way changes (each path with whether it matched by path or by content) and says that a human merges it; it never says that the factory merged it.
- **FR-REPAIRCOMP-010**: For a one-way repair, the issue gets one comment that links the pull request, lists the one-way changes and tells the owner that merging it resumes the issue at the stage where it stopped; the issue's stage label becomes `factory:needs-human`. No relaunch comment is posted at that point.
- **FR-REPAIRCOMP-011**: Sensitive paths stay refused to a repair, as today: a fix that changes a sensitive path outside `.factory/local/` is never committed, one-way or not.
- **FR-REPAIRCOMP-012**: A fix that passes the checks and is not a one-way repair is merged and the issue relaunched, as today.

### Relaunch after the owner merges

- **FR-REPAIRCOMP-013**: When the owner merges the pull request of a one-way repair while the issue is still stopped on that repair, the supervisor, at its next pass, relaunches the issue at the stage and round where it stopped, with the same relaunch comment as after a merged repair, without any owner comment.
- **FR-REPAIRCOMP-014**: That relaunch happens once per one-way repair pull request: later passes do not relaunch the issue again for the same pull request.
- **FR-REPAIRCOMP-015**: While that pull request is open, the supervisor neither relaunches nor repairs the issue; it waits for the owner. When the owner closes it without merging, the supervisor does not relaunch the issue; it keeps waiting for the owner, and an owner comment resumes it as for any stop.
- **FR-REPAIRCOMP-016**: When the owner resumed the issue by a comment before merging the pull request, the later merge does not relaunch the issue again.

### Documentation

- **FR-REPAIRCOMP-017**: `core/docs/WORKFLOW.md`, section *Supervisor and repair*, says that in a monorepo a repair works with the issue's component (its code paths, commands and suite), that an issue not yet bound to a component is repaired only in the shared paths, and that a repair touching a one-way path or content opens its pull request, waits for the owner's merge and relaunches the issue once merged.
- **FR-REPAIRCOMP-018**: A `changelog.d/` fragment says: "Repairs in a monorepo can edit and test the issue's component; a repair that touches a one-way path or content waits for the owner instead of merging."

## States

- Component bound: the repair works in that component (FR-REPAIRCOMP-001 to 003).
- No component bound: shared paths only, every component's suite (FR-REPAIRCOMP-004 to 006).
- One-way repair waiting: pull request open, issue `factory:needs-human`, no relaunch (FR-REPAIRCOMP-010, 015).
- One-way repair merged: one relaunch (FR-REPAIRCOMP-013, 014).
- There is no interactive state: the repair asks no questions.

## Acceptance criteria

1. Components `server=server/` and `agent=agent/`, one-way paths `^agent/`; an `agent` issue stopped `blocked-env`, fix in `agent/tests/run.sh` passing the `agent` suite → the agent could edit `agent/tests/run.sh` and run `agent`'s commands; a pull request is open and not merged; the issue is labelled `factory:needs-human` and its comment links the pull request (FR-REPAIRCOMP-001, 008, 010).
2. The owner merges that pull request → at the next supervisor pass the issue is relaunched at the stage where it stopped; the pass after relaunches nothing more for it (FR-REPAIRCOMP-013, 014).
3. A `server` issue stopped on a failed gate, fix in `server/tests/x.rs` passing the `server` suite → merged and relaunched (FR-REPAIRCOMP-003, 012).
4. A `server` issue's repair agent may not edit `agent/` paths nor run `agent`'s commands (FR-REPAIRCOMP-002).
5. An issue stopped at `spec` with `blocked-env` (no component recorded) → the agent cannot edit `server/`; it fixes `.factory/local/` and every component's suite runs, or it answers `cannot-fix` and the give-up comment says the fix is in component code (FR-REPAIRCOMP-004, 005, 006).
6. One-way pattern contains `token`; a fix that adds the word `token` in `server/src/` code → not merged, waits for the owner (FR-REPAIRCOMP-008).
7. A fix that changes `.github/workflows/ci.yml` → refused as today, whatever the component (FR-REPAIRCOMP-011).
8. The owner closes a one-way repair's pull request without merging → no relaunch; the issue stays `factory:needs-human` (FR-REPAIRCOMP-015).
9. A flat configuration → the repair's permissions, commands and suite are unchanged (FR-REPAIRCOMP-007).
10. `core/docs/WORKFLOW.md` and a `changelog.d/` fragment say what FR-REPAIRCOMP-017 and 018 require.

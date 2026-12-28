# Issue #214 [#211] Treat an environment stop as a base bug when the base branch fails too

Part of #211

**Outcome**
A base branch whose suite fails is fixed once, as a base bug, instead of stopping every issue of that component and burning repairs on each.

**Situation**
The factory checks the base branch only when the developer's `blocked.md` says `Category: base-branch` (WORKFLOW.md). In atalaya the developer wrote `Category: environment` although two failing tests already existed on `main`: the run stopped `blocked-env`, the repair gave up, and the next issue of that component will stop the same way. The base-bug flow itself (AI request with `priority:must`, first in the queue, waiting issues resumed when it closes) already exists and stays as it is.

**Visible behavior**
- A run stops with `Category: environment` → the factory runs the whole suite of the issue's component on the base branch, in a separate worktree, as for `base-branch`.
- It fails there too → the factory opens a base bug (or reuses the open one) and stops the issue as `waiting` for it, without starting a repair.
- It passes there → the stop stays `blocked-env` and goes to repair, as today.
- The base bug is closed → every issue waiting for it is resumed, as today.

**Decision rules**
1. The base check runs for both `base-branch` and `environment` reports; its verdict, not the category, decides between base bug and repair.
2. In a monorepo the check runs the suite of the issue's component; without a component, the whole suite.
3. No repair attempt is counted for an issue that waits for a base bug.
4. One open base bug at a time, as today: a second issue that hits it waits for the same one.

**Acceptance examples**
- Agent issue reports `environment`; `busybox sh agent/tests/run.sh` fails on `main` → base bug opened, issue `factory:waiting`, no repair comment.
- A second agent issue reports `environment` while that base bug is open → it waits for the same base bug.
- Server issue reports `environment`; the server suite passes on `main` → `blocked-env`, repair starts.

**Feature path**
1. Break a test on the base branch, then launch an issue whose developer reports the failure as an environment problem.
2. The run stops as waiting for a new base-bug issue (the work of a `priority:must` AI request); the supervisor's queue shows it first.
3. Fix and close the base bug → the issue is resumed.

**Out of scope**
- Fixing the base bug itself: the factory's normal flow for it.
- Detecting a red base branch before any issue runs.

**Documentation**
- `core/docs/WORKFLOW.md`, the `blocked.md` categories: say that an `environment` report also runs the base check.
- A `changelog.d/` fragment: "An environment stop whose cause also fails on the base branch opens a base bug instead of going to repair, so every issue of that component waits for one fix."

**Depends on**
- nothing.


## Comments by trusted authors

### redjhawk at 2026-12-27T21:59:27Z

The factory is now v1.6.0, which updates a ready branch from `main` before merging it. Continue with the merge.

### redjhawk at 2026-12-28T07:24:33Z

Continue: run the review round that the resolution of `docs/GLOSSARY.md` needs, then merge.


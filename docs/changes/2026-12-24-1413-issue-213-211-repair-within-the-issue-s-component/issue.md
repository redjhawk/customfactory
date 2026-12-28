# Issue #213 [#211] Repair within the issue's component, leaving one-way fixes to the owner

Part of #211

**Outcome**
The owner stops receiving fix recipes for technical stops in a monorepo: the repair fixes the issue's component itself, and still leaves to the owner every change the project reserves for a human.

**Situation**
`repair.sh` gives the repair agent `FACTORY_CODE_PATHS` and `FACTORY_CODE_COMMANDS`, but with `FACTORY_COMPONENTS` it never binds the issue's component, so it gets the defaults (`src/**`, `tests/**`, no commands). In atalaya both repairs (#193, #134 there) were refused write access to `agent/tests/run.sh` and could not run its tests, and answered `cannot-fix`. Separately, `repair.sh` merges every fix that passes the suite: it refuses sensitive paths only, not `FACTORY_ONE_WAY_PATHS` nor `FACTORY_ONE_WAY_PATTERN`.

**Visible behavior**
- An issue bound to a component (its technical specification names it) stops with a technical stop → the repair can edit that component's code paths and run its commands, and `check_fix` runs that component's suite.
- An issue not yet bound to a component (stopped before the technical specification) → the repair keeps only the shared paths (`.factory/local/`, the documentation root) and says so in its summary when the fix needs more.
- The fix touches a one-way path or one-way content → the repair opens its pull request, does not merge it, and stops the issue for the owner with the pull request's link; the queue goes on (see the sibling use case on the queue).
- The owner merges that pull request → the issue is relaunched at the stage where it stopped, as after a merged repair today.
- Any other fix that passes the suite → merged and relaunched, as today.

**Decision rules**
1. The repair uses the component recorded for the issue on its work branch; with none, it uses no component's settings.
2. The repair's write permissions are the component's code paths plus the shared paths it has today; never another component's.
3. A fix is one-way when a changed path matches `FACTORY_ONE_WAY_PATHS` or its diff matches `FACTORY_ONE_WAY_PATTERN`, as for a factory pull request.
4. A one-way fix is never merged by the factory; sensitive paths stay refused, as today.
5. The relaunch after the owner merges a one-way repair happens once, by the supervisor, without an owner comment.

**Acceptance examples**
- Agent-component issue stopped `blocked-env`, fix in `agent/tests/run.sh` (one-way `^agent/`) → pull request open, not merged; issue labelled needs-human with the link; after the owner merges, the issue is relaunched.
- Server-component issue stopped on a failed gate, fix in `server/tests/x.rs` → merged and relaunched.
- Issue stopped at `spec` with `blocked-env` → repair cannot edit `server/`; it fixes `.factory/local/` or answers `cannot-fix` saying the fix is in component code.
- Fix that adds the word `token` in server code → not merged, waits for the owner.

**Feature path**
1. In a monorepo with two components, stop an issue of the second component with `blocked-env` caused by a bug in that component's tests.
2. Let the supervisor start the repair → the repair edits that test file and runs that component's suite.
3. When the component is one-way → a pull request waits for the owner and the issue's comment links it; merge it → the issue resumes.

**Out of scope**
- Repairing a stop that needs a dependency or a sensitive file: still the owner's.
- Detecting a red base branch (sibling use case).

**Documentation**
- `core/docs/WORKFLOW.md`, *Supervisor and repair*: say that a repair works with the issue's component, and that a repair touching a one-way path or content waits for the owner and relaunches the issue once merged.
- A `changelog.d/` fragment: "Repairs in a monorepo can edit and test the issue's component; a repair that touches a one-way path or content waits for the owner instead of merging."

**Depends on**
- nothing.


## Comments by trusted authors

### redjhawk at 2026-12-28T09:41:58Z

`main` is merged into the branch by hand: both sides' tests and documents are kept and the lock is recomputed. Continue with the merge.


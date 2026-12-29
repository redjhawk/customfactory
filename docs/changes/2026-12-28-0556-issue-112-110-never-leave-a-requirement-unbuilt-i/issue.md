# Issue #112 [#110] Never leave a requirement unbuilt in the implementation

Part of #110

**Outcome**
A change never reaches review missing a requirement that the developer decided on its own to drop.

**Situation**
The implement prompt says to keep the technical specification true "when the implementation legitimately differs". An agent read that as licence to leave TS-CART-006 unbuilt and propose deleting it, with the suite green. `blocked.md` has no category for a requirement that conflicts with a project rule.

**Visible behavior**
- The developer builds every `FR-`/`TS-` requirement of the change. It may update the technical specification only for how something is built (files, names, structure), never to remove or weaken a requirement.
- A requirement that needs a package the project lacks → `blocked.md`, `Category: dependency`.
- A requirement that conflicts with a project rule → `blocked.md`, new `Category: conflict`, quoting the requirement and the rule.
- The `implement` gate fails when a requirement line (`FR-…`, `TS-…`) of the change was deleted or emptied, naming it; the agent retries with that message.

**Decision rules**
1. Only the owner removes or changes a requirement.
2. `conflict` is distinct from `dependency`: adding the package would not be enough.

**Acceptance examples**
- TS needs `pino`, the project allows dependencies → `Category: dependency`.
- TS needs `pino`, `AGENTS.md` says "No dependencies" → `Category: conflict` naming TS-CART-006 and the rule; specification untouched.
- The developer deletes TS-CART-006 from the technical specification → gate fails naming it.

**Feature path**
1. Run `implement` on a change whose specification conflicts with a project rule → the stage stops with a conflict report; no requirement was removed.

**Out of scope**
- Where the run goes after these stops: the third use case of this request.

**Documentation**
- `core/docs/WORKFLOW.md` (blocked categories, implement gate), `docs/OPERATING.md` (the `conflict` stop).
- Evaluations: adjust `implement-asks-for-dependency` (no "No dependencies" rule in its fixture), add `implement-stops-on-conflict` (ADR 0004).
- `CHANGELOG.md` entry.

**Depends on**
- nothing.


## Comments by trusted authors

### redjhawk at 2026-12-11T22:50:05Z

Note from PR #109: `implement-asks-for-dependency` already removes the fixture's "No dependencies" rule (with a comment pointing here), so the adjustment this issue lists under Documentation/Evaluations is done. What remains here: the `implement-stops-on-conflict` scenario, which keeps that rule and expects `Category: conflict`, and the prompt rule and gate. Evidence of the problem: a developer left TS-CART-006 unbuilt with a green suite when the rule and the specification contradicted each other (local run 2 of 2026-12-10, and PR #109's first evals check: 2/3).


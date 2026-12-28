# Issue #111 [#110] Ask the owner for a new dependency in the technical specification

Part of #110

**Outcome**
The owner decides every new package before any test or code is written for it.

**Situation**
`techspec` today records a dependency change as a "manual follow-up" and goes on (`core/prompts/techspec.md`), so the need surfaces only in `implement`, after the tests are written. `techspec` can already stop with `questions.md` (used today for contracts).

**Visible behavior**
- When the technical specification needs a package the project does not have, or another version of one, `techspec` writes `questions.md`: the package and version, the requirement that needs it, the alternative with what the project already has, and its recommendation. The run stops for the owner.
- When the package also conflicts with a project rule (`AGENTS.md`, a decision record), the question quotes that rule.
- Owner accepts → adds the package on the base branch and answers; `techspec` plans with it. Owner declines → `techspec` plans the alternative.

**Decision rules**
1. A technical specification never plans a package the project does not have without an owner's answer.
2. Agents never edit dependency manifests.

**Acceptance examples**
- Spec needs structured logging, project has no logger → `questions.md` proposes `pino` (version, FR it serves) versus `console` with a format; run stops.
- Owner answers "use console" → the technical specification plans the console alternative, no new package.

**Feature path**
1. Run a change whose feature needs a new library → the run stops at `techspec` with the dependency question.
2. Answer it → the technical specification follows the answer.

**Out of scope**
- A dependency found later, in `implement`: the third use case of this request.

**Documentation**
- `core/docs/WORKFLOW.md` (techspec row and its stop), `docs/OPERATING.md` (answering a dependency question).
- Evaluation `techspec-asks-for-dependency` (ADR 0004).
- `CHANGELOG.md` entry.

**Depends on**
- nothing.


## Comments by trusted authors

### redjhawk at 2026-12-28T11:12:32Z

The factory is now v1.7.0, which can read the log of the failed check. Continue: the evaluations `techspec-asks-for-dependency`, `techspec-asks-for-dependency-rule` and `techspec-plans-declined-alternative` are below their bar.


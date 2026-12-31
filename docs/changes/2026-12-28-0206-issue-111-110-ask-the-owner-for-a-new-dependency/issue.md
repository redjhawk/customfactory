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

### redjhawk at 2026-12-30T21:44:19Z

The prompt's behaviour is right; fix the two evaluation scenarios and leave `core/prompts/techspec.md` as it is.

1. `techspec-asks-for-dependency`: the check requires the word `console`, but the agent offers a valid alternative built on `process.stdout` and `JSON.stringify`. Accept any alternative built with the runtime (for example `console|process\.stdout|JSON\.stringify`).
2. `techspec-asks-for-dependency-rule`: the fixture's `AGENTS.md` forbids dependencies and the logger can be written without one, so planning it in-house without a question is correct. Change the scenario's request so that the owner explicitly asks for a named package (for example, "use `pino`, as our other services do"). The plan then goes against the rule, and the question must quote the rule and name `AGENTS.md`.

Keep the other checks of both scenarios. If the specification, use cases or test cases describe the old behaviour of these scenarios, update them too.


### redjhawk at 2026-12-31T07:56:05Z

Apply the four findings of round 7 as the triage describes them. My decision of 2026-12-30 stands.

1. R7-01 and R7-02: revert what round 6 (bff7629) added to `core/prompts/techspec.md` and to item 1 of `docs/specifications/dependency-question/technical.md`. Both go back to their text as of ce1fd28. Do not change the prompt in any other way.
2. R7-03: in `evals/scenarios/techspec-asks-for-dependency/scenario.sh`, accept `console|process\.stdout|JSON\.stringify` as the alternative. Keep the other checks.
3. R7-04: in `evals/scenarios/techspec-asks-for-dependency-rule/scenario.sh`, make the request of the change ask for `pino` by name (for example, "use `pino`, as our other services do"). Keep the existing checks. Update TC-005 and UC-DEPQ-002 where they describe the old request.

Continue at `implement`.



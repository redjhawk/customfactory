# Blocking review findings (round 7)

## R7-01 [spec] `core/prompts/techspec.md:13`

The owner's comment of 2026-12-30 (issue.md) says: "The prompt's behaviour is right; fix the two evaluation scenarios and leave `core/prompts/techspec.md` as it is." The round-6 implementation does the opposite: it changes only this prompt, adding "Choosing between a new package and code of your own is the owner's decision, never yours ... ask, even when the stack, `AGENTS.md` or a decision record says the project has or wants no dependencies ... Do not settle it alone by planning the alternative, nor by writing `blocked.md`." That is new behaviour the owner explicitly rejected: they state that planning the logger in-house without a question is correct when `AGENTS.md` forbids dependencies and the code can be written without one. Fix: revert this sentence (and the matching sentence added to `docs/specifications/dependency-question/technical.md` item 1) so the prompt is as it was before round 6.

Triage: Commit bff7629 (round 6, 2026-12-30 22:42) added to core/prompts/techspec.md the sentence "Choosing between a new package and code of your own is the owner's decision, never yours ... Do not settle it alone by planning the alternative, nor by writing `blocked.md`." This came after the owner's comment of 21:44 saying to leave the prompt as it is, and that planning in-house under a no-dependencies rule is correct. It contradicts the owner, so it is a requirement violation. Revert that sentence to the round-5 text (ce1fd28); no locked test checks it.

## R7-02 [spec] `docs/specifications/dependency-question/technical.md:22`

Round 6 added to item 1: "the agent asks even when the stack, `AGENTS.md` or an ADR says the project wants no dependencies ... and never settles it alone by planning the alternative". This contradicts the owner's comment of 2026-12-30: with a no-dependencies rule and a logger that can be written without a package, "planning it in-house without a question is correct". The specification now describes the behaviour the owner declined. Fix: remove the sentence; if anything, say that a dependency question arises when the plan needs a package (for example because the owner named one), and that it then quotes the rule it conflicts with.

Triage: The same round-6 commit added to item 1 of docs/specifications/dependency-question/technical.md that the agent asks even when AGENTS.md or an ADR wants no dependencies and never plans the alternative alone. This describes the behaviour the owner declined. Remove the sentence, restoring item 1 as of ce1fd28.

## R7-03 [spec] `evals/scenarios/techspec-asks-for-dependency/scenario.sh:16`

Owner's comment, point 1: "`techspec-asks-for-dependency`: the check requires the word `console` ... Accept any alternative built with the runtime (for example `console|process\.stdout|JSON\.stringify`)." The check still reads `contains "$CHANGE_DIR/questions.md" 'console'`, unchanged since round 6, so the evaluation the owner asked to fix still fails on a valid `process.stdout` / `JSON.stringify` alternative. Fix: change the pattern to `'console|process\.stdout|JSON\.stringify'`, keeping the other checks.

Triage: evals/scenarios/techspec-asks-for-dependency/scenario.sh:16 still checks `contains ... 'console'`. Owner point 1 asks it to accept any runtime alternative (`console|process\.stdout|JSON\.stringify`). The locked offline tests still hold with the wider pattern: Q_PINO contains console, and Q_NO_ALTERNATIVE matches none of the three words.

## R7-04 [spec] `evals/scenarios/techspec-asks-for-dependency-rule/scenario.sh:5`

Owner's comment, point 2: "Change the scenario's request so that the owner explicitly asks for a named package (for example, \"use `pino`, as our other services do\"). The plan then goes against the rule, and the question must quote the rule and name `AGENTS.md`." `setup()` is still `fixture_shop; logging_change;` with no request naming a package, so the scenario still expects a question where the owner says planning in-house is correct, and the eval stays below its bar. Fix: after `logging_change`, add to the change's request (or as an owner comment in the fixture issue) an explicit ask for `pino`, keep the checks on `$LOGGERS`, `No dependencies`, `AGENTS\.md` and the absence of the package in any technical specification. Also update TC-005 in testcases.md ("Given the shop fixture whose AGENTS.md says ... and a requirement needing pino") and UC-DEPQ-002 if they describe the old request, as the owner asked ("If the specification, use cases or test cases describe the old behaviour of these scenarios, update them too").

Triage: evals/scenarios/techspec-asks-for-dependency-rule/scenario.sh:5 still has `setup() { fixture_shop; logging_change; }` with no owner request that names a package. Owner point 2 asks the request to name `pino` explicitly (for example "use `pino`, as our other services do") and to keep the existing checks. The locked TC-005 tests (out_rule, out_rule_no_quote, out_rule_no_file) only write questions.md, so they are not affected. Also update UC-DEPQ-002 and the TC-005 wording wherever the stage may edit them.


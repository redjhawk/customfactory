# Testing rules: independent tests, and no "latest entry" checks

## Purpose

The `factory-testing-rules` skill, which the test authors of every project read, says nothing about shared test data or about files that grow. Tests that rely on what another test left, or on whatever entry is newest in a changelog or a history, pass today and break when the order of tests changes or when a newer entry is added. The skill must teach two more rules, written for any project, and its evaluation must show a test author applying them. Use case of request #127.

## Actors

- **Test author**: the agent (or person) that writes tests in a project following the skill, in the factory's tests stage or elsewhere.
- **Reviewer**: reads the skill to judge tests.
- **Owner of a project**: installs or updates the factory and gets the skill.

## Definitions

- **Growing record**: a file or collection that gains entries over time and keeps the old ones, such as a changelog, a history, a log or an append-only list. The entry at its top (or end) changes each time an entry is added.

## Scope

- The skill `factory-testing-rules` (`SKILL.md` and, where useful, its examples), as shipped in `skills/` and as installed into projects.
- The skill's behavioural evaluation in `evals/scenarios/`.
- `CHANGELOG.md`.

## Exclusions

- The factory's own tests in `tests/`: the sibling use cases of #127. The one exception is the skill's own offline tests, which FR-TESTRULES-010 covers.
- Every other skill and stage prompt.
- `core/docs/SKILLS.md`: it does not exist yet (#122); when it exists, it is updated by that issue or a later one, not here.
- Checking existing tests of any project against the new rules.

## Behaviour

### The two rules

The skill states, next to its existing rules, and in the same style (one bolded rule with a short explanation):

1. **Independent tests.** Each test prepares the data it needs itself (its own fixtures, records, files or state) and never depends on what another test created, changed or left behind, nor on the order the tests run in. A test passes run alone, run with the others, and run in any order.
2. **The entry the test is about, not the latest.** A test about one entry of a growing record finds that entry by what identifies it (its version, its date, its key or its title) and checks it; it never takes "the latest", "the first" or "the topmost" entry as the one under test. Adding a newer entry to the record never breaks the test.

Both rules are worded for any project and any language: they name no factory file, stage, command or tool. They may use a changelog and a history as examples.

### Evaluation

- The skill's evaluation includes at least one scenario per new rule in which a test author, given the skill and a task that does not mention the rule, writes tests, and a script checks the outcome:
  - **Growing record**: the test author is asked to test the changelog entry (or history entry) of one given version X in a record where X is not the topmost entry. The check: the tests pass, and still pass after a newer entry is added above X.
  - **Independent tests**: the test author is asked to write at least two test scenarios that need fixtures or stored data. The check: the tests pass when run all together, when each test is run alone, and in reverse order.
- The existing scenario of the skill (tests that catch wrong implementations) keeps passing.
- The offline tests check that the existing scenario still builds with the updated skill, not that its content stays as it is: a later change may edit that scenario without having to edit the skill's offline tests (#135).
- Each scenario passes at the bar the evaluation sets for scenarios.

### Delivery

- Projects receive the updated skill through installation and `factory update`, like any other change to a factory skill.

## Failure flows

- None user-facing: the change is guidance and its evaluation. A test author who breaks a rule makes its evaluation scenario fail.

## Requirements

- **FR-TESTRULES-001**: The `factory-testing-rules` skill states the rule that each test prepares its own data and never depends on what another test left behind or on the order of tests.
- **FR-TESTRULES-002**: The skill states the rule that a test about an entry of a growing record (a changelog, a history) finds that entry by what identifies it and never checks the latest, first or topmost entry in its place.
- **FR-TESTRULES-003**: Neither rule names a factory-specific file, stage, command or tool; both apply to any project and language.
- **FR-TESTRULES-004**: The skill's existing rules stay, with the same meaning.
- **FR-TESTRULES-005**: The skill is covered by an evaluation scenario in which a test author, asked to test the entry of version X of a changelog where X is not the topmost entry, writes tests that pass, and still pass after a newer entry is added above X.
- **FR-TESTRULES-006**: The skill is covered by an evaluation scenario in which a test author writes at least two test scenarios on fixtures or stored data, and the tests pass run together, each run alone, and in reverse order.
- **FR-TESTRULES-007**: The task given to the test author in each new scenario does not state the rule the scenario checks.
- **FR-TESTRULES-008**: A project that installs the factory, or updates it, gets the skill with both rules.
- **FR-TESTRULES-009**: `CHANGELOG.md` has an entry for the change.
- **FR-TESTRULES-010**: The offline tests of the skill check that its existing evaluation scenario (tests that catch wrong implementations) still builds with the updated skill, and hold no copy of that scenario's content: editing the scenario, with no change to its behaviour, leaves the offline tests green.

## Acceptance criteria

- A test author asked to check the changelog entry of version X → its test reads section X, not the topmost; adding a section for a newer version above X leaves the test green.
- A test author writing two scenarios on fixtures → each creates its own; each passes run alone and both pass in either order.
- Running the skill's evaluation → its scenarios, old and new, pass at their bar.
- Editing the existing scenario without changing what it sets up → the skill's offline tests stay green, and they still fail when the scenario no longer builds.
- Reading the skill → the two rules contain no reference to the factory's own files, stages or commands.

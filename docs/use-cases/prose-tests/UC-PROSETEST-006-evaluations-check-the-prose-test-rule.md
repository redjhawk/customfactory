# UC-PROSETEST-006: Evaluations check the rule on its examples

**Covers:** FR-PROSETEST-012

## Actor

Maintainer running the evaluations.

## Preconditions

- The evaluations of the test author and of the standards reviewer have a scenario for each acceptance example of the specification.

## Main flow

1. The maintainer runs the evaluations of the test author and of the standards reviewer.
2. The test author scenarios give a documentation-only issue (no test file, `no-tests.md` with the reason) and a change to a command's message and guide (a test of the message, none of the guide).
3. The standards reviewer scenarios give a diff with a test that searches `functional.md` for a sentence (a `test` finding asking to remove it) and a diff with a test that parses a fragment's `Step:` line (no such finding).
4. Each scenario passes at the bar the evaluation sets.

## Alternative and error flows

- **2a. The task text:** it does not state the rule the scenario checks.
- **4a. A scenario falls below the bar:** the evaluation fails and names the scenario.

## Postconditions

- Each acceptance example is checked by an evaluation scenario.

# UC-TESTRULES-003: The skill's evaluation shows a test author applying the rules

**Covers:** FR-TESTRULES-005, FR-TESTRULES-006, FR-TESTRULES-007, FR-TESTRULES-004

## Actor

Maintainer of the factory.

## Preconditions

- The evaluation of the skill exists in `evals/scenarios/` with its existing scenario (tests that catch wrong implementations).

## Main flow

1. The maintainer runs the skill's evaluation.
2. In the growing record scenario, a test author is asked to test the changelog entry of version X, where X is not the topmost; the task does not state the rule. A script checks that the tests pass and still pass after a newer entry is added above X.
3. In the independent tests scenario, a test author is asked to write at least two scenarios that need fixtures or stored data; the task does not state the rule. A script checks that the tests pass together, each alone, and in reverse order.
4. The existing scenario still passes.
5. Every scenario reaches the bar the evaluation sets.

## Alternative and error flows

- **2a. The test author reads the topmost section:** the check after adding a newer entry fails, and so does the scenario.
- **3a. A scenario relies on data another one left:** the run of a single test or in reverse order fails, and so does the scenario.

## Postconditions

- The maintainer knows the skill makes a test author apply both rules without being told.

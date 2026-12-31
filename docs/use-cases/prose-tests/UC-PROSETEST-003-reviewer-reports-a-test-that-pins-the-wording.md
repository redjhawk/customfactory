# UC-PROSETEST-003: The standards reviewer reports a test that pins the wording of prose

**Covers:** FR-PROSETEST-009

## Actor

Standards reviewer.

## Preconditions

- The diff adds or changes a test that searches `functional.md` (or another document for people) for a sentence, or asserts that a phrase is absent from it.

## Main flow

1. The standards reviewer reads the tests in the diff.
2. They recognise that the test asserts the wording of prose.
3. They report a finding of category `test` on that test, citing the `factory-testing-rules` rule, asking to remove the test.
4. Triage sends the finding back as for any test finding.

## Alternative and error flows

- **2a. The test is outside the diff:** existing wording tests are not reported.
- **2b. The test checks machine-read text:** see UC-PROSETEST-004.

## Postconditions

- The review has a `test` finding that asks to remove the wording test.

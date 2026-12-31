# UC-PROSETEST-004: The standards reviewer leaves a test of machine-read text alone

**Covers:** FR-PROSETEST-010

## Actor

Standards reviewer.

## Preconditions

- The diff has a test in which a script parses a changelog fragment's `Step:` line (or a test that checks a command's printed message).

## Main flow

1. The standards reviewer reads the tests in the diff.
2. They see that the text under test is read or printed by a program: a field a script parses, or a command's output.
3. They make no finding on the test for its subject.

## Alternative and error flows

- **2a. The test also searches a guide for a sentence:** that part gets the finding of UC-PROSETEST-003.

## Postconditions

- The review has no `test` finding about wording on this test.

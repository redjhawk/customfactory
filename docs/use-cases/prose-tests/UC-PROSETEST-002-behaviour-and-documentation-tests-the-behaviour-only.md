# UC-PROSETEST-002: A change with behaviour and documentation is tested for its behaviour only

**Covers:** FR-PROSETEST-005, FR-PROSETEST-007, FR-PROSETEST-008

## Actor

Test designer and test author (stage agents).

## Preconditions

- The change modifies a command's error message and its guide.

## Main flow

1. The test designer writes test cases for the behaviour, which ask for automated tests, and marks the test cases of the guide as checked by review.
2. The test author writes a test that checks the message the command prints.
3. They write no test that searches the guide.
4. The red gate checks the test cases: each one not marked as checked by review is referenced by a changed test.
5. The gate passes although no test references the test cases marked as checked by review.
6. The reviewers check the guide.

## Alternative and error flows

- **4a. A test case not marked as checked by review is referenced by no changed test:** the gate fails and names it, as before.
- **2a. The change modifies a parsed field or marker:** the test checks it, since it is machine-read text.

## Postconditions

- The tests cover the behaviour, including the machine-read text the change modifies, and none searches prose.
- A test case marked as checked by review never fails the red gate for lacking a test.

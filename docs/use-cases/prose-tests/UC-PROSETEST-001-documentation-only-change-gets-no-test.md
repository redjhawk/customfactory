# UC-PROSETEST-001: A documentation-only change gets no test

**Covers:** FR-PROSETEST-005, FR-PROSETEST-006, FR-PROSETEST-011

## Actor

Test designer and test author (stage agents); the owner reads the outcome.

## Preconditions

- The issue only edits prose for people (for example, it asks to say "release v1.5.0 consumed the fragment" in a specification), plus its changelog fragment.

## Main flow

1. The test designer writes the test cases of the change and marks each one as checked by review; none asks for an automated test.
2. The test author sees that the change edits only prose.
3. They change no test file and write `no-tests.md` giving the reason: the change edits only prose.
4. The red gate finds no test case that asks for an automated test and does not fail.
5. The run goes on to implementation and review.
6. The reviewers check the prose.

## Alternative and error flows

- **3a. The change also modifies behaviour:** see UC-PROSETEST-002.
- **3b. The author writes a wording test anyway:** the standards review reports it (UC-PROSETEST-003).
- **6a. Reading the workflow:** `core/docs/WORKFLOW.md` says that for a documentation-only change the tests stage writes no test and records the reason in `no-tests.md`, and that the reviewers check the prose.

## Postconditions

- No test file changed; `no-tests.md` states the reason.
- The run reached review.

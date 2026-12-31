# UC-DEPQ-003: The owner accepts and the technical specification plans the package

**Covers:** FR-DEPQ-004, FR-DEPQ-006, FR-DEPQ-009, FR-DEPQ-011

## Actor

Owner; technical specifier.

## Preconditions

- The run is stopped on a dependency question (UC-DEPQ-001).

## Main flow

1. The owner adds the package on the base branch.
2. The owner answers in a comment on the issue, accepting it (optionally giving another version).
3. The factory resumes `techspec`.
4. The technical specifier reads the answer as an acceptance.
5. It plans with the package at the version the owner gave, otherwise the version of the question, and maps it to the `FR-` IDs it serves, even if the change's branch does not show the package yet (the base branch is merged before the tests stage).
6. It removes the earlier `questions.md`.
7. The technical specification does not list the dependency as a manual follow-up.
8. The run goes on to the next stage and does not stop again on this question.

## Alternative and error flows

- **2a. Owner accepts at another version:** the plan uses that version.
- **2b. Owner accepted but did not add the package:** see UC-DEPQ-008.

## Postconditions

- The technical specification plans the package; `questions.md` is gone; no agent edited a manifest.

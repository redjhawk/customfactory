# UC-DEPQ-007: Dependency and contract questions share one stop

**Covers:** FR-DEPQ-001, FR-DEPQ-010

## Actor

Owner; technical specifier.

## Preconditions

- The plan needs a new package, and the contract has a gap only the owner settles.

## Main flow

1. The technical specifier writes one `questions.md` with both questions, numbered 1 and 2 in one sequence.
2. The run stops once; both questions are posted on the issue.
3. The owner answers both in one comment.
4. The factory resumes `techspec`, which follows both answers.

## Alternative and error flows

- **3a. Only one answered:** the unanswered question is asked again (UC-DEPQ-005 for the dependency question).

## Postconditions

- One stop, one `questions.md`, removed once all are answered.

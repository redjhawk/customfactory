# UC-DEPQ-004: The owner declines and the technical specification plans the alternative

**Covers:** FR-DEPQ-007, FR-DEPQ-009, FR-DEPQ-011

## Actor

Owner; technical specifier.

## Preconditions

- The run is stopped on a dependency question that proposes `pino` against `console` with a fixed line format.

## Main flow

1. The owner answers in a comment: "use console".
2. The factory resumes `techspec`.
3. The technical specifier reads the answer as a decline.
4. It plans the alternative built with what the project already has (`console` with the format) and names no new package.
5. It removes the earlier `questions.md`.
6. The run goes on and does not stop again on this question.

## Alternative and error flows

- **3a. Several packages:** each is accepted or declined on its own; the plan follows each answer.

## Postconditions

- The technical specification names no new package; `questions.md` is gone.

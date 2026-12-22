# UC-REQPREP-010: The skill's evaluation plays the interview turn by turn

**Covers:** FR-REQPREP-013, FR-REQPREP-014, FR-REQPREP-015

## Actor

Maintainer of the factory, running the evaluation of the `factory-request` skill.

## Preconditions

- The evaluation scenario covering `skill:factory-request` exists under `evals/`.
- The scenario's first owner message is a need that leaves three functional decisions open and states no priority.

## Main flow

1. The maintainer runs the evaluation of `factory-request`.
2. The evaluation sends the owner's first message and keeps the assistant's messages of the turn.
3. While the turn holds a ❓ question, a scripted owner answers `yes` in the same session and the evaluation keeps the next turn's messages.
4. The session ends at the first turn without a ❓ question, or after 12 owner answers.
5. The evaluation reads every assistant message of every turn and checks that:
   - each question turn holds exactly one ❓ and exactly one ➡️;
   - a turn without ❓ holds no ➡️;
   - there are at least three question turns;
   - one question turn asks the priority question (names `must`, `should`, `could` and `wont`).
6. The evaluation passes and keeps the transcript, every assistant message and every owner answer in order, in its results.
7. The maintainer reads the result.

## Alternative and error flows

- **5a. A turn holds two ❓, two ➡️, or a question without ➡️:** the evaluation fails and names the turn and the reason.
- **5b. The question turns are spread over two messages of one turn, so a turn holds two questions:** the evaluation fails and names the turn.
- **5c. Fewer than three question turns, or no priority question:** the evaluation fails with that reason.
- **5d. A turn without ❓ holds a ➡️:** the evaluation fails and names the turn.
- **2a. The session cannot start, or cannot be resumed for the next turn:** the evaluation reports an infrastructure error, not a failure.

## Postconditions

- A change to the skill or the model that asks several questions in one message, or skips the priority question, shows in the evaluation.
- The results hold the transcript of the session, turn by turn.

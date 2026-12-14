# UC-REQPREP-002: The owner answers one question at a time

**Covers:** FR-REQPREP-004

## Actor

Owner, running `/factory-request`.

## Preconditions

- The owner described a need with three open decisions.

## Main flow

1. The skill sends a message with the first question, its options and its recommended answer, worded so that "yes" accepts it.
2. The owner answers.
3. The skill sends a message with the second question, in the same form.
4. The owner answers; the skill asks the third question the same way.
5. The owner answers; the skill goes on to the slices and the issues.

## Alternative and error flows

- **1a. A fact can be read from the project:** the skill looks it up and does not ask.
- **2a. The owner answers differently from the recommendation:** the skill takes the answer and moves to the next question.
- **2b. The answer closes another open decision:** the skill does not ask that one.

## Postconditions

- Three open decisions gave three messages, one question each; no question was asked before the previous one was answered.

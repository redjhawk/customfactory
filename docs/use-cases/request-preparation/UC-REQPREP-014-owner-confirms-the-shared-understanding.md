# UC-REQPREP-014: The owner confirms the shared understanding as a last question

**Covers:** FR-REQPREP-004

## Actor

Owner, running `/factory-request`.

## Preconditions

- The interview asked its questions and the owner answered all of them.

## Main flow

1. The skill summarises the decisions taken.
2. The skill sends one message that asks the owner to confirm the shared understanding: `❓ **Shared understanding**: …`, with its options and a ➡️ recommendation to confirm, worded so that "yes" accepts it.
3. The owner confirms.
4. The skill goes on to the slices and the issues.

## Alternative and error flows

- **1a. The summary is sent alone:** a message that asks nothing (a summary, a report) carries no ➡️ recommendation.
- **3a. The owner corrects a decision:** the skill takes the correction and asks the confirmation again, as one ❓ with its ➡️.
- **R1. A message holds a ➡️ without a ❓:** the interview evaluation fails and names the turn.

## Postconditions

- The closing confirmation is one ❓ question with its ➡️; no message of the session holds a ➡️ without its ❓.

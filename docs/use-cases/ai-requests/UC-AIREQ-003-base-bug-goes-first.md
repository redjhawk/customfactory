# UC-AIREQ-003: A base bug opens as an AI request and goes first

**Covers:** FR-AIREQ-003, FR-AIREQ-005, FR-AIREQ-006, FR-AIREQ-007, FR-AIREQ-008, FR-AIREQ-011

## Actor

Factory; the owner reads the result.

## Preconditions

- The tests fail on the base branch during a run (for example #140).
- No base bug is open.
- An owner request `priority:must` has a ready use case.

## Main flow

1. The factory opens an issue labelled `type:ai-request` and `priority:must` (creating missing labels), with the base bug's title and a body as in UC-AIREQ-002.
2. It opens the base bug as a sub-issue of the AI request, labelled `base-bug`, `type:technical` and the factory label.
3. The run of #140 waits for the base bug to be closed, as today.
4. On the next pass the supervisor puts the base bug before every other candidate, including the `must` request's use case.
5. The base bug is never held by the request in focus, and its AI request never becomes the request in focus.
6. The summary shows `ai-request #N: must, set by the factory`.

## Alternative and error flows

- **0a. Another change finds the base branch failing while the base bug is open:** it waits for that base bug; no second base bug or AI request is opened.
- **1a. The AI request cannot be opened:** the run stops, saying the AI request could not be opened.
- **2a. The base bug cannot be opened:** the run stops as today; the AI request stays open with no work, and the rerun reuses it (UC-AIREQ-008).
- **5a. The owner relabels the AI request `priority:wont`, or leaves no or conflicting priority labels:** the base bug is not launched, with the reason of the priority rules.

## Postconditions

- The AI request carries neither `base-bug` nor the factory label.

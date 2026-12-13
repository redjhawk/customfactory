# UC-AIREQ-004: The owner changes the priority of an AI request

**Covers:** FR-AIREQ-009, FR-AIREQ-010, FR-AIREQ-014

## Actor

Owner.

## Preconditions

- AI request #131 was opened by the factory with `priority:should`.
- Other `should` requests have ready candidates.

## Main flow

1. The owner replaces `priority:should` on #131 with `priority:could`.
2. On its next pass the supervisor reads the label as the owner's choice and leaves it unchanged.
3. The work of #131 waits behind every `should` request's candidates.
4. The summary shows `ai-request #131: could, set by the owner`.

## Alternative and error flows

- **1a. The owner sets `priority:wont`:** the work is listed as not launched, `priority won't`.
- **1b. The owner removes every priority label or leaves two:** the summary shows `no priority` or `conflicting priority labels`, and the work is not launched with that reason. The factory adds, removes or changes nothing.
- **4a. The owner changes nothing:** the summary shows `ai-request #131: should, set by the factory`.

## Postconditions

- The factory never touched a priority label after opening the AI request.
- The AI request is a request for every rule of the priority queue (focus, `won't`, conflicting labels).

# UC-AIREQ-006: See AI requests in the summary and with `--dry-run`

**Covers:** FR-AIREQ-014, FR-AIREQ-015, FR-AIREQ-016

## Actor

Owner.

## Preconditions

- Open AI request #131 (`priority:should`, factory's), AI request #134 relabelled `priority:wont` by the owner, and base bug #133 whose AI request is open.
- A free place to launch.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The summary has one line per open AI request: `ai-request #131: should, set by the factory`, `ai-request #134: won't, set by the owner`.
3. The queue line shows `#133 (base bug)` first, then candidates, an AI request's candidate as `#132 (should, ai-request)`.
4. A `not launched` line lists #134's work with `priority won't`.
5. Nothing is launched, opened, labelled or commented.

## Alternative and error flows

- **3a. No free place to launch:** the queue and not launched lines are not printed, as for the priority queue.
- **2a. An AI request without or with conflicting priority labels:** its line shows `no priority` or `conflicting priority labels`.

## Postconditions

- The owner knows each AI request's priority, who set it, and what the next pass would launch.

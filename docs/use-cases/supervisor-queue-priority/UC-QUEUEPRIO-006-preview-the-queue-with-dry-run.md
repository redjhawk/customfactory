# UC-QUEUEPRIO-006: Preview the queue with `factory supervise --dry-run`

**Covers:** FR-QUEUEPRIO-015, FR-QUEUEPRIO-016, FR-QUEUEPRIO-007

## Actor

Owner.

## Preconditions

- Two requests with ready use cases, one `priority:could` and one `priority:must`.
- Optionally a request labelled `priority:wont`.

## Main flow

1. The owner runs `factory supervise --dry-run`.
2. The factory prints the summary: the queue line with each candidate and its request's priority, the `must` request's first use case first.
3. It prints one `not launched` line per excluded issue with its reason.
4. It launches, labels and comments nothing.
5. The owner relabels the `must` request `priority:wont` and runs the dry run again.
6. Its use cases are now listed as `priority won't`, and the other request's use cases are candidates.

## Alternative and error flows

- **2a. No free place to launch:** the queue and exclusion lines are not printed, as today.

## Postconditions

- No label or comment was added by the dry run.
- The owner knows what the next pass would launch and why the rest would not.

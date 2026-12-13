# UC-QUEUEPRIO-003: A priority label on an issue that is not a request is ignored

**Covers:** FR-QUEUEPRIO-005

## Actor

Owner (Supervisor acts).

## Preconditions

- A request #118 labelled `priority:could`, with a use case labelled `priority:must`.
- A loose issue labelled `priority:high`.

## Main flow

1. The supervisor starts a pass.
2. It treats the use case as if it had no priority label, so it is ordered as `could` with its request.
3. It treats the loose issue as if it had no priority label: it stays a candidate after every use case of the request in focus.
4. The summary has a line for each of the two issues with the reason `priority only applies to requests`.

## Alternative and error flows

- **2a. The labelled issue is a technical task or a base bug:** same treatment as the loose issue or the use case.

## Postconditions

- The label changed neither whether the issue is launched nor its place in the queue.
- The owner learns from the summary that priority belongs on the request.

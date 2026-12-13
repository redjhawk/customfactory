# UC-QUEUEPRIO-002: A request without a launchable priority launches nothing

**Covers:** FR-QUEUEPRIO-002, FR-QUEUEPRIO-003, FR-QUEUEPRIO-004, FR-QUEUEPRIO-007, FR-QUEUEPRIO-010, FR-QUEUEPRIO-014

## Actor

Owner (Supervisor acts).

## Preconditions

- A request with ready use cases and one of: no priority label (or only a `priority:*` label that is none of the four), `priority:wont`, or two or more priority labels (for example `priority:must` and `priority:could`).
- A use case of the request may also be blocked by an open issue.

## Main flow

1. The supervisor starts a pass.
2. It reads the priority labels of the request.
3. It launches none of the request's use cases and never gives it the focus.
4. It lists each use case once as not launched, with the reason `no priority`, `priority won't` or `conflicting priority labels`; this reason comes before any `blocked by #N` or focus reason.
5. It does not close, comment on or relabel the request, which stays open.
6. The owner changes the label, for example `priority:wont` to `priority:should`.
7. At the next pass the use cases are candidates and ordered as in UC-QUEUEPRIO-001.

## Alternative and error flows

- **3a. A use case of the request is already in the factory:** it is not stopped, relabelled or commented on; it goes on.
- **6a. The owner changes the label while a run is going:** nothing running is stopped; the change applies at the next pass.

## Postconditions

- No use case of the request was launched while its priority was missing, `won't` or conflicting.
- The summary tells the owner the reason for each one.

# UC-QUEUEPRIO-005: A request with an issue in the factory keeps the focus

**Covers:** FR-QUEUEPRIO-008, FR-QUEUEPRIO-010, FR-QUEUEPRIO-014

## Actor

Owner (Supervisor acts).

## Preconditions

- Request #118 has a use case in the factory (labelled `ai-dev`, no `factory-hold`) and other ready use cases.
- Request #119 has ready use cases.

## Main flow

1. The owner labels #119 `priority:must`.
2. The supervisor starts its next pass.
3. Among the requests with an issue in the factory it picks #118 (highest priority, then lowest number), whatever the priority of #119.
4. It launches only candidates of #118, and lists #119's use cases as not launched, reason `request #118 comes first`.
5. The pass repeats until #118 has no issue left in the factory.
6. #119 then takes the focus, ahead of any lower-priority request.

## Alternative and error flows

- **3a. Several requests have an issue in the factory:** the one with the highest priority, then the lowest number, is in focus.
- **3b. #118 has `priority:wont`, no priority or conflicting labels:** it is never in focus; its issue already in the factory is not stopped.
- **5a. #118 has no candidate left but still has an issue in the factory:** it keeps the focus; nothing of #119 is launched, unless every issue of #118 in the factory waits for a person (see UC-FOCUSWAIT-001).

## Postconditions

- The label change on #119 stopped, commented on and relabelled nothing.
- #118 finished its work in the factory before #119 started.

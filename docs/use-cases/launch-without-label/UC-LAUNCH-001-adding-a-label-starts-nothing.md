# UC-LAUNCH-001: Adding a label starts nothing

**Covers:** FR-LAUNCH-001, FR-LAUNCH-011

## Actor

Owner (or anyone with triage rights).

## Preconditions

- Issue #50 is open and has no stage label.
- The project may have the supervisor on or off.

## Main flow

1. The owner adds `ai-dev` to #50.
2. No factory run starts.
3. The owner adds `priority:must`, a stage label or any other label, or removes one. Still no run starts.
4. If the supervisor is on and #50 is a candidate of its queue, the supervisor's next pass may launch it (UC-LAUNCH-003); the label change was not the cause.

## Alternative and error flows

- **1a. #50 belongs to a request in focus with `priority:should` and carries `ai-dev` but no stage label:** the queue treats it as a candidate like any other use case; `ai-dev` neither excludes it nor counts it as in the factory.
- **1b. The supervisor is off:** nothing ever launches #50 until the owner dispatches or runs it locally (UC-LAUNCH-002).

## Postconditions

- No run, no comment and no stage label were added because of the label change.
- `ai-dev` on the issue has no effect on the factory.

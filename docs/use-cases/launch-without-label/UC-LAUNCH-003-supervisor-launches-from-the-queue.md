# UC-LAUNCH-003: The supervisor launches from the queue without a label

**Covers:** FR-LAUNCH-003, FR-LAUNCH-005, FR-LAUNCH-014

## Actor

Supervisor.

## Preconditions

- The supervisor is on.
- A request with `priority:must` has a ready use case #60; no use case carries `ai-dev` or a stage label.

## Main flow

1. The supervisor starts a pass and reads which issues are in the factory from the stage-label rule (open, stage label, no `factory-hold`).
2. It picks #60 as the next candidate of its queue.
3. It dispatches the factory workflow with number 60 and posts its launch comment on #60.
4. It adds no label to #60.
5. The run starts and puts `factory:spec` on #60; #60 is now in the factory.
6. On later passes, #60 is not launched again while its run is waiting to start or running.

## Alternative and error flows

- **3a. The dispatch fails (GitHub refuses, network):** #60 is not launched, the pass summary says the launch of #60 failed, and #60 stays a candidate at the next pass.
- **5a. The run fails before it sets a stage label:** #60 is not in the factory; the supervisor launches it again only as a candidate, after the wait it gives a launched issue.
- **1a. An issue with `factory:small` or `factory:tickets` only:** it is not in the factory, because those are not stage labels.

## Postconditions

- #60 was launched with a launch comment and without any `ai-dev` label.
- Development in progress is counted from stage labels only.

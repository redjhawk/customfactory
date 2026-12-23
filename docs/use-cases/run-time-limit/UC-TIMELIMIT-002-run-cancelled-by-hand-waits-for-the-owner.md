# UC-TIMELIMIT-002 A run cancelled by hand waits for the owner

**Covers:** FR-TIMELIMIT-003, FR-TIMELIMIT-004, FR-TIMELIMIT-005, FR-TIMELIMIT-006, FR-TIMELIMIT-007

## Actor

Owner; supervisor.

## Preconditions

- An issue is in the factory (it has a stage label).
- Its last factory run ended `cancelled`, and no stop marker was reported after it.

## Main flow

1. The owner cancels the run by hand, 37 minutes into a job whose time limit is 240.
2. On its next pass, the supervisor finds a cancelled run whose job ran for less than the time limit.
3. The supervisor launches, relaunches and repairs nothing for the issue and does not count it as busy.
4. The summary line for the issue reads `cancelled by hand, waiting for the owner`.
5. The owner relaunches the issue when they choose to; the request keeps the focus meanwhile, as today.

## Alternative and error flows

- **A1, the job's duration or the job time limit cannot be determined:** the run is handled as cancelled by hand (steps 3 and 4).
- **A2, the run was cancelled while queued (its job never ran):** today's handling applies, unchanged.
- **A3, a stop marker came after the cancelled run:** the stop marker decides, as today.

## Postconditions

- Nothing is relaunched, commented or labelled for the issue by the supervisor.
- No summary line reads `last run cancelled, no stop`.

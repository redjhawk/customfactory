# UC-AWAITED-002: An awaited issue the owner holds is not launched

**Covers:** FR-AWAITED-005, FR-AWAITED-006

## Actor

Owner (reads the supervisor's summary); supervisor.

## Preconditions

- The setting of UC-AWAITED-001, with #242 labelled `factory-hold`.

## Main flow

1. The supervisor finds #242 awaited by #228 and #229.
2. #242 carries `factory-hold`, so it is not launched.
3. Its line reads `#242	not launched	label factory-hold; #228, #229 wait for it`.
4. Nothing changes on GitHub for #242.
5. The free place goes on to the rest of the queue.

## Alternative and error flows

- **2a. Other holds:** the same happens with another excluding label, a request without priority, `priority:wont` or conflicting priority labels, or an author who is not trusted. The line gives the reason it has today, followed by `; #228, #229 wait for it`.
- **2b. Open dependency:** #242 depends on an open issue: its line reads `blocked by #N; #228, #229 wait for it`, and it is not launched (see UC-AWAITED-003).
- **3a. One waiting issue:** the line names that issue alone, for example `; #228 wait for it`, with the numbers lowest first.
- **5a. Hold removed:** the owner removes `factory-hold`; the next pass launches #242 as in UC-AWAITED-001.

## Postconditions

- The owner's hold and priority are never overridden.
- The owner sees from the line which stopped issues the hold keeps waiting.

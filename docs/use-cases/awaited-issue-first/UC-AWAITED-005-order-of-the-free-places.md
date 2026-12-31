# UC-AWAITED-005: The free places go to awaited issues after base bugs and before the rest

**Covers:** FR-AWAITED-007, FR-AWAITED-008, FR-AWAITED-009

## Actor

Supervisor (the owner reads the queue line).

## Preconditions

- One free place, nothing running.
- Base bug #40 and awaited issue #242 are both ready.
- Awaited issues #50 (request `priority:should`) and #60 (request `priority:must`) are ready.

## Main flow

1. The supervisor orders the places: issues whose wait has ended, update retries, base bugs, awaited issues, the rest of the queue.
2. With #40 and #242 ready, #40 takes the place. #242 waits for a later place.
3. With only #50 and #60 ready, #60 takes it: awaited issues go by the priority of their request (must, should, could, none), then lowest number.
4. The queue line lists the awaited issues in that place, each with its request's priority.

## Alternative and error flows

- **3a. Same priority:** #50 and #55 are both of `should` requests. #50 goes first.
- **3b. No priority:** an awaited issue with no such priority or no request goes after those with one.

## Postconditions

- Base bugs keep their place ahead; awaited issues go ahead of ordinary queue candidates, whatever their priority.

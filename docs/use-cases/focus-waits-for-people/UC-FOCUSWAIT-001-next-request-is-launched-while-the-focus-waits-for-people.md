# UC-FOCUSWAIT-001: The next request's work is launched while the request in focus waits for people

**Covers:** FR-FOCUSWAIT-001, FR-FOCUSWAIT-002, FR-FOCUSWAIT-006, FR-FOCUSWAIT-008

## Actor

Owner (Supervisor acts).

## Preconditions

- Request #118 (`priority:must`) has #196 stopped with questions, and #193 and #134 given up. It has no candidate use case.
- Request #122 (`priority:must`) has a ready use case #145 (priority gate passed, no `factory-hold`, no open blocker).
- `FACTORY_QUEUE_BY_REQUEST` is not `off`; a place is free under `FACTORY_MAX_ACTIVE`.

## Main flow

1. The supervisor starts a pass and finds that every issue of #118 in the factory waits for a person.
2. It does not put #118 in focus. It chooses the request in focus among the other requests with the existing focus order: #122.
3. It launches #145, the first candidate of #122 in queue order.
4. It writes the summary, which says why the focus moved (see UC-FOCUSWAIT-004).
5. The issues of #118 stay as they are: nothing is stopped, relabelled or commented on.

## Alternative and error flows

- **1a. #118 has an issue `waiting for #170`, and #170 waits for a person (given up, questions):** that issue waits for a person too; #118 still waits for people.
- **1b. #118 has an issue `waiting for #170`, and #170 is running or relaunched by the factory on its own:** that issue goes on without the owner; #118 keeps the focus (UC-FOCUSWAIT-002).
- **2a. No other request has a candidate:** nothing of a request is launched; the summary ends the line with `next: none`.
- **3a. `FACTORY_MAX_ACTIVE=1` and #145 of #122 is already running:** nothing else is launched. The issues of #118 do not count toward the cap; #145 does.

## Postconditions

- #145 is in development; the number of issues in development does not exceed `FACTORY_MAX_ACTIVE`.
- No issue of #118 was changed.

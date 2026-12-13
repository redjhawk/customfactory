# UC-QUEUEPRIO-001: One priority label on a request orders the queue

**Covers:** FR-QUEUEPRIO-001, FR-QUEUEPRIO-009, FR-QUEUEPRIO-011, FR-QUEUEPRIO-012, FR-QUEUEPRIO-013, FR-QUEUEPRIO-015, FR-QUEUEPRIO-017

## Actor

Owner (Supervisor acts).

## Preconditions

- Two requests, #118 labelled `priority:could` and #119 labelled `priority:must`, each with ready use cases.
- Nothing is in the factory.
- A loose issue exists, with no request.

## Main flow

1. The supervisor starts a pass.
2. It reads the one priority label of each request.
3. It puts #119 in focus (highest priority, then lowest number).
4. It orders the candidates of #119 by their place in its sub-issue list, then by the ranking agent, then by age.
5. It places the loose issue after every candidate of a request.
6. It launches the first candidates it has room for, and posts a launch comment that quotes no `priority:high`/`priority:low` label.
7. Its summary queue line shows each candidate with its request's priority, such as `#120 (must)`; the loose issue shows none.
8. It lists #118's use cases as not launched, reason `request #119 comes first`.

## Alternative and error flows

- **3a. Same priority:** the request with the lowest number takes the focus.
- **4a. The ranking agent fails:** the order falls back to priority, sub-issue place, then age, and the summary says the queue goes by age.
- **4b. The ranking agent prefers a `could` candidate:** it never moves it ahead of a candidate of a higher priority.
- **3b. `FACTORY_QUEUE_BY_REQUEST=off`:** no request is in focus; every candidate is ordered by priority, then sub-issue place, then ranking, then age; #118's use cases are not held by focus.
- **2a. A request cannot be read for a use case (GitHub refuses, network fails):** that use case is treated as an issue of no request.
- **2b. `priority:high` or `priority:low` on a request:** not read as a priority.

## Postconditions

- The use cases of #119 run before those of #118.
- Nothing without a priority was launched.
- A request without a candidate takes no focus.
- The owner can read each candidate's priority in the summary.

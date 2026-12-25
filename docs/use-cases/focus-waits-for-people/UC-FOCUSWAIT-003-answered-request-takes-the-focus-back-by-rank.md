# UC-FOCUSWAIT-003: An answered request takes the focus back by its rank

**Covers:** FR-FOCUSWAIT-004, FR-FOCUSWAIT-006

## Actor

Owner (Supervisor acts).

## Preconditions

- Request #118 (`priority:must`) waited for people; the supervisor launched #145 of request #122 (`priority:must`), which is running.
- #122 has further ready use cases.

## Main flow

1. The owner answers the questions on #196 of #118.
2. The supervisor resumes #196; it runs.
3. On its next pass #118 has an issue that goes on without the owner, so it takes part in the focus choice again.
4. #118 ranks first (same priority as #122, lowest number), so it takes the focus.
5. At the next free place the supervisor launches #118's ready use case before #122's next one; #122's use cases are listed `request #118 comes first`.
6. #145 keeps running; nothing running is stopped.

## Alternative and error flows

- **4a. #118 is `priority:could` and #122 is `priority:must`:** #122 ranks first and keeps the focus. At the next free place #122's next candidate is launched; #118's ready use case is listed `request #122 comes first`.
- **4b. #130 (`priority:must`) waited and now has a ready use case, and #122 is also `priority:must`:** at the same rank the lowest number wins; #122 keeps the focus.
- **4c. Owner request and AI request of the same priority:** the owner request ranks first, as today.
- **5a. `FACTORY_MAX_ACTIVE` is reached:** nothing is launched until a place frees up.

## Postconditions

- Having waited gave #118 no precedence: the choice depends only on the state of this pass.

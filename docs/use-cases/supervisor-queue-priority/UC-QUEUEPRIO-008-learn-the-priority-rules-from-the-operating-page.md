# UC-QUEUEPRIO-008: Learn the priority rules from the operating page alone

**Covers:** FR-QUEUEPRIO-018

## Actor

Owner who reads only `docs/OPERATING.md`.

## Preconditions

- The change is released.
- The owner has requests waiting and has not read `core/docs/WORKFLOW.md`.

## Main flow

1. The owner opens the supervisor part of `docs/OPERATING.md`.
2. They learn the four labels `priority:must`, `priority:should`, `priority:could` and `priority:wont`, and that the owner sets one on each request; its use cases inherit it.
3. They learn that a request without `priority:must`, `priority:should` or `priority:could` launches nothing.
4. They learn the queue order and how the request in focus is chosen.
5. They learn that `priority:wont` keeps a request from launching, and that conflicting priority labels launch nothing.
6. They learn that `factory-hold` sets one use case aside without changing the request's priority.
7. They match each summary reason (`no priority`, `priority won't`, `conflicting priority labels`, `priority only applies to requests`) to its meaning and the fix.
8. They label their requests with the new labels.

## Alternative and error flows

- **2a. Search the page for `priority:high` or `priority:low`:** nothing is found, so the owner is never told to use labels the supervisor ignores.
- **8a. The owner labels a use case instead of its request:** the summary shows `priority only applies to requests`, which the page explains.

## Postconditions

- The owner labels requests with labels the supervisor honours, and no request is left unlabelled by mistake.

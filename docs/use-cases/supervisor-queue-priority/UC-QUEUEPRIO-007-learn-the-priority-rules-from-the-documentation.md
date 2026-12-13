# UC-QUEUEPRIO-007: Learn the priority rules from the documentation

**Covers:** FR-QUEUEPRIO-018, FR-QUEUEPRIO-017

## Actor

Owner.

## Preconditions

- The change is released.

## Main flow

1. The owner opens the supervisor section of `core/docs/WORKFLOW.md` or `docs/OPERATING.md`.
2. They find the four labels `priority:must`, `priority:should`, `priority:could` and `priority:wont`, and that priority is set only on requests.
3. They find the queue order, the request in focus, `won't`, conflicting labels, `factory-hold` for one use case, and the summary reasons.
4. They read the `CHANGELOG.md` entry of the change.

## Alternative and error flows

- **2a. Search for `priority:high` or `priority:low`:** nothing is found in `core/`, `docs/OPERATING.md`, `README.md`, `skills/` or `templates/`.

## Postconditions

- The owner can label requests and read the summary without reading the code.

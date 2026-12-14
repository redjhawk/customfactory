# UC-REQPREP-009: Learn how a request is prepared from the documentation

**Covers:** FR-REQPREP-012

## Actor

Owner.

## Preconditions

- The owner has the project's documentation.

## Main flow

1. The owner reads `README.md` and `docs/OPERATING.md` where they describe preparing a request.
2. Both say that `/factory-request` asks the request's priority and labels the request with it.
3. Both say that `factory doctor` and the installer create the four priority labels.
4. `docs/OPERATING.md` does not mention `priority:high` or `priority:low`.

## Alternative and error flows

- **1a. The owner looks for the change in `CHANGELOG.md`:** an entry describes it.

## Postconditions

- The owner knows to expect the priority question and which labels exist.

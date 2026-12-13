# UC-AIREQ-007: Learn the AI request rules from the documentation

**Covers:** FR-AIREQ-017

## Actor

Owner or maintainer.

## Preconditions

- The change is released.

## Main flow

1. The reader opens `core/docs/WORKFLOW.md`, `docs/OPERATING.md` and `docs/GLOSSARY.md`.
2. Each describes the `type:ai-request` type, when the factory opens one, and the priority it gives.
3. They state that the owner may change that priority and the factory never does.
4. They state the order against owner requests and base bugs.
5. The reader finds the change in `CHANGELOG.md`.

## Alternative and error flows

- **2a. The reader looks for the term in the glossary:** `docs/GLOSSARY.md` defines AI request and owner request.

## Postconditions

- The reader can predict where the factory places its own work and when it runs.

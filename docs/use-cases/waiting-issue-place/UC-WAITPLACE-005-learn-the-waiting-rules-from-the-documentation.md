# UC-WAITPLACE-005: Learn the waiting rules from the documentation

**Covers:** FR-WAITPLACE-013, FR-WAITPLACE-014, FR-WAITPLACE-015, FR-WAITPLACE-016, FR-WAITPLACE-017, FR-WAITPLACE-018

## Actor

Owner, or a maintainer reading the supervisor.

## Preconditions

- The change is released.

## Main flow

1. The owner reads `core/docs/WORKFLOW.md`, *Supervisor and repair*: an issue that waits for another issue or a base bug takes no place; it resumes when that issue closes and a place is free, before update retries and new issues, by request priority then lowest number; with `FACTORY_MAX_ACTIVE=0` it is still resumed and nothing new starts.
2. In `docs/OPERATING.md`, the `waiting-issue` and `base-bug` rows and the `FACTORY_MAX_ACTIVE` text say the same, including that `0` still resumes it.
3. In `docs/GITHUB.md`, the `FACTORY_MAX_ACTIVE` row says issues that wait for another issue do not count.
4. *Giving it work* in `docs/OPERATING.md` no longer has "When the queue locks itself".
5. The header comment of `core/bin/supervisor.mjs` says a waiting issue holds no place.
6. The release changelog shows the fragment announcing the change.

## Alternative and error flows

- **4a. Old entry still present:** the owner would look for a way to unlock the queue that no longer applies; that entry is removed.

## Postconditions

- The documentation describes the behaviour of the supervisor.

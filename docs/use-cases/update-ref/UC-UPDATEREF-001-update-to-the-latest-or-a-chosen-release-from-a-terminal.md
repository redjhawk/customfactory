# UC-UPDATEREF-001 Update to the latest or a chosen release from a terminal

**Covers:** FR-UPDATEREF-001, FR-UPDATEREF-002

## Actor

Owner.

## Preconditions

- A project with the factory installed; the owner has a terminal in it.

## Main flow

1. The owner runs `factory update --check` without `--ref`.
2. The command works on the latest release and reports the version state, as today.
3. The owner runs `factory update --check --ref v0.8.2` (or `factory update --ref v0.8.2`).
4. The command accepts the ref as a release tag and works on that release, as today.

## Alternative and error flows

- **A1, large numbers:** `--ref v12.0.10` is accepted: each group is one or more digits.
- **E1, any other value:** see UC-UPDATEREF-002.

## Postconditions

- The command acted on the latest release or on the named release, as before this change.

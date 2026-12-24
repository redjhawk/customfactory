# UC-UPDATEREF-002 The terminal rejects a ref that is not a release tag

**Covers:** FR-UPDATEREF-003

## Actor

Owner.

## Preconditions

- A project with the factory installed; the owner has a terminal in it.

## Main flow

1. The owner runs `factory update --check --ref 'v1.2.3; touch x'` (or the same with `factory update --ref ...`).
2. The command exits with a non-zero status.
3. The error names the value received and the expected format `vX.Y.Z`.
4. Nothing is downloaded, no project file changes, and the command contained in the value does not run: no file `x` appears.

## Alternative and error flows

- **A1, malformed tags:** `v1.2`, `1.2.3`, `v1.2.3-rc1` and `'v1.2.3 '` are rejected the same way.
- **A2, shell syntax:** `'$(id)'`, `` '`id`' `` and `"v1.2.3' && echo x '"` are rejected the same way; nothing is executed or echoed from the value.

## Postconditions

- The project and the installed factory are unchanged; the owner knows the expected format.

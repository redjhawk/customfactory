# UC-UPDATEREF-006 Learn the ref and owner rules from the documentation

**Covers:** FR-UPDATEREF-009

## Actor

Owner.

## Preconditions

- The owner has the project documentation the factory installs and `docs/SECURITY.md`.

## Main flow

1. The owner opens `core/docs/UPDATING.md`.
2. It says that only the repository owner can launch `factory-update` by hand, and that `ref` (and `factory update --ref`) must be a release tag `vX.Y.Z` or empty for the latest release.
3. The owner opens `docs/SECURITY.md`.
4. It says that workflow inputs and repository variables reach the workflows' scripts as data, never as shell code, and that manual runs of `factory-update` are owner-only.
5. The release notes (the `changelog.d/` fragment) state the change.

## Alternative and error flows

- None.

## Postconditions

- The owner knows what to type in `ref` and who may launch the workflow.

## Documentation

- `core/docs/UPDATING.md`, `docs/SECURITY.md` and a `changelog.d/` fragment.

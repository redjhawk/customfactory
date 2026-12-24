# UC-REPAIRCOMP-008 Learn the repair rules from the documentation

**Covers:** FR-REPAIRCOMP-017, FR-REPAIRCOMP-018

## Actor

Owner.

## Preconditions

- The owner runs a monorepo with the factory and wonders what a repair may touch and when it merges.

## Main flow

1. The owner opens the *Supervisor and repair* section of `core/docs/WORKFLOW.md`.
2. It says that in a monorepo a repair works with the issue's component (code paths, commands, suite), and that an issue not yet bound to a component is repaired only in the shared paths.
3. It says that a repair touching a one-way path or content opens its pull request, waits for the owner's merge and relaunches the issue once merged.
4. In the release notes, the changelog says: "Repairs in a monorepo can edit and test the issue's component; a repair that touches a one-way path or content waits for the owner instead of merging."

## Alternative and error flows

- **A1, the owner has no components:** the section still states that a one-way repair waits for the owner.

## Postconditions

- The owner knows what to expect without reading the scripts.

# UC-REQPREP-006: The installer creates the priority labels

**Covers:** FR-REQPREP-009

## Actor

Owner, installing the factory in a project.

## Preconditions

- The project has a GitHub repository.

## Main flow

1. `gh` is authenticated for the repository; the owner runs the installer.
2. The installer creates each missing label among `priority:must`, `priority:should`, `priority:could` and `priority:wont`, and leaves existing ones unchanged.
3. The installation completes; the four labels exist.

## Alternative and error flows

- **1a. No `gh`, `gh` not authenticated, no GitHub repository, or GitHub refuses:** the installation completes and prints one line saying the priority labels were not created and that `factory doctor` creates them.

## Postconditions

- Either the four labels exist, or the owner was told to run `factory doctor`.

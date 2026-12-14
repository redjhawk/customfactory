# UC-LAUNCH-006: A leftover `FACTORY_LABEL` setting changes nothing

**Covers:** FR-LAUNCH-011, FR-LAUNCH-012, FR-LAUNCH-013

## Actor

Owner.

## Preconditions

- A project's configuration or repository variables still set `FACTORY_LABEL=foo`.

## Main flow

1. The owner adds the label `foo` to an issue.
2. No run starts; the factory, the supervisor and the installed workflows do not read `FACTORY_LABEL`.
3. The owner runs `factory doctor`.
4. It reports nothing about the factory label, existing or not.
5. A pull request the factory opens is still titled `ai-dev #<n>: <title>`, not with `foo`.

## Alternative and error flows

- **1a. The owner installs or updates the project:** the configuration templates and installed workflows contain no `FACTORY_LABEL`.

## Postconditions

- The leftover value changed no behaviour.

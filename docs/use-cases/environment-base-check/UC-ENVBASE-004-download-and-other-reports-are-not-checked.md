# UC-ENVBASE-004: Download reports and other categories behave as before

**Covers:** FR-ENVBASE-008, FR-ENVBASE-009

## Actor

Factory run; the owner reads the stop.

## Preconditions

- A stage ended with a `blocked.md`.

## Main flow

1. The report says `Category: environment` and is about a download.
2. The factory treats it as a `dependency` report and stops the run for the owner.
3. It does not check the base branch.

## Alternative and error flows

- **1a. `Category: base-branch`:** the base check runs as before; a passing check runs the stage again with that verdict.
- **1b. Any other category, or no known category:** handled as before this change, with no base check.

## Postconditions

- The stop is the same as before this change; no base bug is opened because of these reports.

# UC-SUPERSEDE-003 A run that opens no update, or finds nothing outdated, closes nothing

**Covers:** FR-SUPERSEDE-006, FR-SUPERSEDE-007, FR-SUPERSEDE-009

## Actor

Update workflow.

## Preconditions

- The project has the `factory-update` workflow installed.

## Main flow

1. The workflow runs and finds no release newer than the installed one.
2. It opens or refreshes no pull request, and closes and comments nothing, including any open update pull request or notice of an older release.

## Alternative and error flows

- **A1, declined release:** the pull request of the latest release was closed without merging. The run opens nothing and closes nothing.
- **A2, `FACTORY_UPDATES=off`:** the run opens nothing and closes nothing.
- **A3, own pull request:** the workflow runs again for v1.3.4 while its own pull request is open. That pull request and its notice are refreshed, not closed or commented as superseded.
- **A4, no outdated pull request:** the run opens the v1.3.4 update; nothing is closed or commented and the notice has no "holds your changes" line.
- **A5, unrelated items:** pull requests or issues with another label, another branch name, or a newer or equal release are never closed or commented.

## Postconditions

- Only outdated update pull requests and their notices can be closed; the new release's pull request and notice, and all branches, remain.

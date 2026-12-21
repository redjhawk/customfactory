# UC-PRIOMIG-007: GitHub cannot be read or a change is refused

**Covers:** FR-PRIOMIG-015, FR-PRIOMIG-017, FR-PRIOMIG-022

## Actor

Owner (running `factory update`, or reading the update pull request).

## Preconditions

- The project has the factory installed on a version older than the migration release.

## Main flow

1. The owner runs `factory update` where GitHub cannot be read (no `gh`, not authenticated, no GitHub repository, or no network).
2. The files are updated as usual; no change is made on GitHub.
3. The migration section says the migration did not run, why, and to follow `core/docs/UPDATING.md`.
4. The owner does the migration by hand from that document.

## Alternative and error flows

- **1a. One change is refused (a label, an AI request, a sub-issue link):** it is listed in the section as failed with its issue; the other changes are made; the owner fixes the listed issue by hand.
- **1b. Only the pull requests cannot be read:** the issues are migrated as usual, including `ai-dev` on issues; the `ai-dev` part lists `pull requests failed: they could not be read` with the reason; the owner removes `ai-dev` from pull requests by hand (UC-PRIOMIG-003).
- **Any case:** `factory update` exits as it would without the migration and the update pull request is still opened.

## Postconditions

- The update of the files is complete.
- The owner knows what was not migrated and how to do it.

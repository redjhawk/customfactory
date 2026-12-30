# UC-UPNOTES-005 An update with upgrade notes waits for the owner

**Covers:** FR-UPNOTES-006, FR-UPNOTES-007

## Actor

Update workflow, for the owner of a project with `FACTORY_UPDATES=auto`.

## Preconditions

- A release has the upgrade note "Give `FACTORY_TOKEN` the Actions permission".

## Main flow

1. The update workflow opens the update pull request and the notice.
2. The notice starts with "**Your decision is needed:**" and gives as the reason that a release has upgrade notes to act on.
3. The pull request and the notice show the note under an `Upgrade notes` heading, before any `Optional notes` heading.
4. The pull request stays open.
5. The owner takes the action, then merges the pull request.

## Alternative and error flows

- **A1, several versions:** installed 1.6.0, latest 1.8.0; 1.7.0 has upgrade notes and 1.8.0 only optional notes. The update is held, whatever the newest version has.
- **A2, only optional notes in every version:** 1.7.0 and 1.8.0 have only optional notes; the update is not held (UC-UPNOTES-004).

## Postconditions

- No update merges by itself while a version in it asks something of the owner.

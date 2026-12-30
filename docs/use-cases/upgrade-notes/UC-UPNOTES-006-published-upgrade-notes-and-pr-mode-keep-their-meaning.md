# UC-UPNOTES-006 Published upgrade notes and `pr` mode keep their meaning

**Covers:** FR-UPNOTES-009, FR-UPNOTES-010

## Actor

Update workflow, for the owner of a project.

## Preconditions

- Either a release published before this change has an `### Upgrade notes` section that holds only optional advice (as v1.6.0), with `FACTORY_UPDATES=auto`;
- or `FACTORY_UPDATES=pr` (or unset) and a release with only optional notes.

## Main flow

1. The update workflow opens the update pull request.
2. With `auto` and the old release, it holds the update like any upgrade note (the notice says "**Your decision is needed:**"), whatever the items say.
3. With `pr`, the pull request stays open for a human, whatever notes it has.

## Alternative and error flows

- **A1, none:** old changelog entries are never rewritten.

## Postconditions

- Existing releases behave as before; `pr` never merges by itself.

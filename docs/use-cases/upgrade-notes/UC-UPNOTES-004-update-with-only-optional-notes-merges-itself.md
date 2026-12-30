# UC-UPNOTES-004 An update with only optional notes merges itself

**Covers:** FR-UPNOTES-006, FR-UPNOTES-008

## Actor

Update workflow (`factory-update`), for the owner of a project with `FACTORY_UPDATES=auto`.

## Preconditions

- A new release has only optional notes, no upgrade notes.
- The update leaves no file to merge by hand.

## Main flow

1. The update workflow opens the update pull request and the notice.
2. The pull request's description and the notice show the note under an `Optional notes` heading; no `Upgrade notes` heading appears.
3. The notice says nothing needs the owner, as for an update with no notes.
4. The checks pass and the pull request merges itself.
5. The owner reads the optional note in the closed notice.

## Alternative and error flows

- **A1, file to merge by hand:** a `*.factory-new` file is left; the update is held as today.
- **A2, failing checks:** the pull request stays open as today.
- **A3, no notes:** no notes heading appears; the update behaves as today.

## Postconditions

- The project is updated without waiting for the owner, who can still read the optional note.

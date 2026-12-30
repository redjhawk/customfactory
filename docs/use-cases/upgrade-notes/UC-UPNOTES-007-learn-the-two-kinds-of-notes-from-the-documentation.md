# UC-UPNOTES-007 Learn the two kinds of notes from the documentation

**Covers:** FR-UPNOTES-011, FR-UPNOTES-012, FR-UPNOTES-014

## Actor

Maintainer, and owner of a project.

## Preconditions

- The maintainer must write a fragment, or the owner wonders what holds an automatic update.

## Main flow

1. The maintainer opens `changelog.d/README.md` or `docs/RELEASING.md`.
2. They find: upgrade notes are what a project must do; optional notes are what it may do or should know; when the release works as before without the action, it is an optional note.
3. They find that only upgrade notes hold an automatic update, and that a change the update itself makes in the project is not something the owner must do, with the example of a replaced workflow file the project did not edit (no upgrade note; at most an optional note).
4. The fragment and entry templates show `### Optional notes` between `### Upgrade notes` and `### Changes`; `apply` is described as upgrade notes, then optional notes, then changes.
5. The owner opens `core/docs/UPDATING.md` and the header comment of `templates/github/workflows/factory-update.yml`: with `auto` only upgrade notes hold an update, and optional notes appear in the pull request and notice under their own heading.
6. The release's changelog fragment tells the owner that optional notes no longer hold an automatic update.

## Alternative and error flows

- **A1, none:** each page is enough on its own for its reader.

## Postconditions

- The maintainer chooses the right kind; the owner knows what holds an update.

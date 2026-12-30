# UC-UPNOTES-008 The owner updates the local prompts by hand

**Covers:** FR-UPNOTES-013

## Actor

Owner of this repository.

## Preconditions

- The change is merged; `.factory/local/prompts/implement.md` and `review-spec.md` could not be edited by its stages.

## Main flow

1. The owner opens the follow-up note in the change folder.
2. It tells them to update both prompts: `### Upgrade notes` only when a project must act, `### Optional notes` for what it may do or should know, and a check that an action a project must take is an upgrade note.
3. The owner edits the prompts.

## Alternative and error flows

- **A1, not done yet:** agents keep writing the old single kind of notes; nothing else breaks.

## Postconditions

- Agents of this repository write fragments with the two kinds of notes.

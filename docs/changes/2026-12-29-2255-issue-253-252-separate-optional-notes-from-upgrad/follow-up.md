# Manual follow-up of #253

The code stages may not edit these files of this repository; change them by hand.

- `.factory/local/prompts/implement.md`: where it describes the changelog fragment, keep `### Upgrade notes` only for what a project must do (the release does not work as before without the action). Add `### Optional notes`, between `### Upgrade notes` and `### Changes`, for what a project may do or should know. A change that the update itself makes in a project (a workflow file it replaces) is not an upgrade note.
- `.factory/local/prompts/review-spec.md`: the reviewer checks that every action a project must take is an upgrade note, and that an optional note is not written as an upgrade note, since only upgrade notes hold an automatic update.
- `.github/workflows/factory-update.yml` of this repository receives the new header comment through the update of the release containing #253; do not edit it by hand.

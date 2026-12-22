## Version step and changelog fragment

This repository releases once a day: your change does not touch `core/VERSION` or `CHANGELOG.md`. It adds its own changelog fragment, `changelog.d/<issue>.md` (the issue you implement), in the format of `changelog.d/README.md`: the first line `Step: patch`, `Step: minor` or `Step: major`, then `### Upgrade notes` only when a project must or may do something, then `### Changes`. The daily release raises `core/VERSION` by the largest step of the pending fragments and turns them into one `CHANGELOG.md` entry. The `green` gate checks the fragment with `tools/release.sh check`, and fails when `core/VERSION` or `CHANGELOG.md` changed.

Choose the step from what installed projects see, using the compatibility rules of `docs/RELEASING.md`:

- **major**: a project or a change in flight stops working without action: a stage renamed or removed, a `state.json` field changing meaning, a setting removed or its old name dropped, a file the installer manages moved.
- **minor**: something new a project can use: a stage, a setting, a label, a prompt or skill behaviour, an option of a script; or a changed default.
- **patch**: a fix or an internal change that keeps every documented behaviour: a bug fix, clearer wording that does not change what an agent does, tests, documentation.

When unsure between two steps, take the larger. Say in the fragment what the change does for a project, not how it is built.

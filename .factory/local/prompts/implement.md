## Version and changelog

Every change merged into this repository is released on its own as `vX.Y.Z`, so your change carries its version: raise `core/VERSION` by one step above the base branch's and add its entry at the top of `CHANGELOG.md`, in the format of `docs/RELEASING.md` (`## X.Y.Z — YYYY-MM-DD`, today's date, then `### Upgrade notes` only when a project must or may do something, then `### Changes`). The `green` gate checks both.

Choose the step from what installed projects see, using the compatibility rules of `docs/RELEASING.md`:

- **major** (`X+1.0.0`): a project or a change in flight stops working without action: a stage renamed or removed, a `state.json` field changing meaning, a setting removed or its old name dropped, a file the installer manages moved.
- **minor** (`X.Y+1.0`): something new a project can use: a stage, a setting, a label, a prompt or skill behaviour, an option of a script; or a changed default.
- **patch** (`X.Y.Z+1`): a fix or an internal change that keeps every documented behaviour: a bug fix, clearer wording that does not change what an agent does, tests, documentation.

When unsure between two steps, take the larger. Say in the changelog entry what the change does for a project, not how it is built. When the base branch's version moved after you started (another change was released), take the next step from the new base version and keep your entry above the others.

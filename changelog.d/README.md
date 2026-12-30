# Pending changelog fragments

Each change merged into `main` adds one file here, `changelog.d/<issue>.md` (a change without an issue uses a
short name, `changelog.d/<branch>.md`), instead of raising `core/VERSION` and writing `CHANGELOG.md`. Once a day
`auto-release.yml` turns the pending fragments into one release: the largest step among them raises `core/VERSION`,
their sections become one `CHANGELOG.md` entry, and the files are removed. See [docs/RELEASING.md](../docs/RELEASING.md).

```markdown
Step: minor

### Upgrade notes

- What a project must do. Leave the section out when there is nothing to do.

### Optional notes

- What a project may do or should know. Leave the section out when there is nothing to say.

### Changes

- What the change does for a project, not how it is built.
```

The first line is `Step: patch`, `Step: minor` or `Step: major`, chosen by the compatibility rules of
[docs/RELEASING.md](../docs/RELEASING.md). `tools/release.sh check <file>` checks a fragment.

## Upgrade notes or optional notes

Both sections are optional, and each one present has at least one `- ` item.

- *Upgrade notes* are what a project must do: an action of its owner without which the release does not work as before (a token permission to grant, a renamed setting to change).
- *Optional notes* are what a project may do or should know: a new setting worth trying, a behaviour worth knowing.

To choose, ask whether the release works as before without the action: when it does, write an optional note. Only upgrade notes hold an automatic update (`FACTORY_UPDATES=auto`); optional notes appear in the update pull request and its notice, and the update merges itself.

A change that the update itself makes in a project is not something its owner must do. Example: the update replaces a workflow file the project did not edit, so that is no upgrade note; at most an optional note says what the new workflow does.

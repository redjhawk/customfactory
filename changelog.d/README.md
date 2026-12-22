# Pending changelog fragments

Each change merged into `main` adds one file here, `changelog.d/<issue>.md` (a change without an issue uses a
short name, `changelog.d/<branch>.md`), instead of raising `core/VERSION` and writing `CHANGELOG.md`. Once a day
`auto-release.yml` turns the pending fragments into one release: the largest step among them raises `core/VERSION`,
their sections become one `CHANGELOG.md` entry, and the files are removed. See [docs/RELEASING.md](../docs/RELEASING.md).

```markdown
Step: minor

### Upgrade notes

- What a project must or may do. Leave the section out when there is nothing to do.

### Changes

- What the change does for a project, not how it is built.
```

The first line is `Step: patch`, `Step: minor` or `Step: major`, chosen by the compatibility rules of
[docs/RELEASING.md](../docs/RELEASING.md). `tools/release.sh check <file>` checks a fragment.

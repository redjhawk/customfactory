# UC-UPNOTES-003 The changelog entry shows upgrade notes, then optional notes, then changes

**Covers:** FR-UPNOTES-005

## Actor

Release (`tools/release.sh apply`, run by the daily `auto-release` workflow).

## Preconditions

- Two pending fragments: one with an optional note, one with an upgrade note.

## Main flow

1. `apply` reads the pending fragments.
2. It writes the release's `CHANGELOG.md` entry with `### Upgrade notes` (the upgrade note), then `### Optional notes` (the optional note), then `### Changes`.
3. Within each section the items keep the issue order.

## Alternative and error flows

- **A1, only optional notes:** the entry has `### Optional notes` and `### Changes`, no `### Upgrade notes`.
- **A2, no notes:** the entry has only `### Changes`; no empty heading is written.

## Postconditions

- Readers of the changelog see what they must do first, then what they may do.

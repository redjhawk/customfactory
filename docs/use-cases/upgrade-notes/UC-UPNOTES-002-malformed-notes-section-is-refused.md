# UC-UPNOTES-002 A malformed or empty notes section is refused

**Covers:** FR-UPNOTES-002, FR-UPNOTES-003, FR-UPNOTES-004

## Actor

Maintainer, or the release (`tools/release.sh`).

## Preconditions

- A pending fragment in `changelog.d/` has an `### Optional notes` heading and no `- ` item, or a heading such as `### Optional Notes`.

## Main flow

1. The maintainer runs `tools/release.sh check`.
2. The check fails (exit status not 0).
3. Its output names the fragment's path and the empty section (or the unknown heading).
4. The maintainer fixes the fragment; the check passes.

## Alternative and error flows

- **A1, empty upgrade notes:** an `### Upgrade notes` heading with no `- ` item fails the same way.
- **A2, other headings:** any `#`, `##` or `###` heading other than `### Upgrade notes`, `### Optional notes` and `### Changes` (for example `### Notes`) fails, naming the file and the heading.
- **A3, release:** `tools/release.sh next` or `apply` on the same fragments refuse to run, print the check's message and change no file.

## Postconditions

- No release is made from an invalid fragment; the message tells what to fix and where.

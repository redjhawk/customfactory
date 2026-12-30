# UC-UPNOTES-001 Maintainer writes optional notes in a fragment

**Covers:** FR-UPNOTES-001

## Actor

Maintainer.

## Preconditions

- A change adds a setting a project may try, with nothing required.

## Main flow

1. The maintainer writes a fragment in `changelog.d/` with `### Optional notes` and one `- ` item ("Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries"), then `### Changes`.
2. The maintainer runs `tools/release.sh check`.
3. The check accepts the fragment.

## Alternative and error flows

- **A1, upgrade notes only:** a fragment with `### Upgrade notes` and `### Changes` is accepted.
- **A2, both kinds:** a fragment with both notes sections and `### Changes` is accepted.
- **A3, neither:** a fragment with only `### Changes` is accepted.

## Postconditions

- All four forms pass the check, each section present having at least one `- ` item.

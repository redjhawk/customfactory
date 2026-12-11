# UC-FOLDERRULE-005: Release a later version without repeating the folder command rules entry

**Covers:** FR-FOLDERRULE-015, FR-FOLDERRULE-016

## Actor

Maintainer of the factory.

## Preconditions

- `CHANGELOG.md` has the folder command rules entry in its `## 0.10.0` section.
- The maintainer prepares a newer release (for example 0.11.0) that has nothing to do with folder command rules.

## Main flow

1. The maintainer writes the new section at the top of `CHANGELOG.md` with only the bullets about the new release.
2. The maintainer runs `tests/run.sh`.
3. The offline tests look for the folder command rules entry in the `## 0.10.0` section, not in the topmost one, and pass.
4. The maintainer releases.

## Alternative and error flows

- **3a. The `## 0.10.0` section lacks the entry:** the tests fail and name the 0.10.0 section, even when another section mentions folder command rules.
- **1a. The 0.11.0 section still holds the bullet "Nothing changes for folder command rules…":** it is removed; the other bullets and sections stay as they are (FR-FOLDERRULE-016).

## Postconditions

- No release after 0.10.0 needs a line about folder command rules to keep the tests green.
- The `## 0.11.0` section has no line about folder command rules.

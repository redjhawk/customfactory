# UC-AIREQ-010: A later release does not break the release check of the base bug link

**Covers:** FR-AIREQ-021

## Actor

Maintainer of the factory, who releases a version and runs the offline tests (`tests/run.sh`).

## Preconditions

- `CHANGELOG.md` has a `## 1.2.2` section saying the base bug is linked to (made a sub-issue of) its AI request (FR-AIREQ-020).
- The tests of #144 are locked.

## Main flow

1. The maintainer prepares a later release: `core/VERSION` is set to `1.3.0` and `CHANGELOG.md` gets a `## 1.3.0` section above `## 1.2.2`.
2. The maintainer runs `tests/run.sh`.
3. The check of the `## 1.2.2` section still finds it and its statement about the base bug link.
4. The check of `core/VERSION` accepts `1.3.0`, since it is not below `1.2.2`.
5. The suite passes, and the release pull request needs no edit to the tests of #144.

## Alternative and error flows

- **4a. `core/VERSION` is below `1.2.2`** (for example `1.2.1`): the version check fails, so a release that goes backwards is caught.
- **3a. The `## 1.2.2` section is removed or no longer says the base bug is linked to its AI request:** the changelog check fails.

## Postconditions

- No release above `1.2.2` makes the suite fail without a regression.
- The release entry of the base bug link stays checked.

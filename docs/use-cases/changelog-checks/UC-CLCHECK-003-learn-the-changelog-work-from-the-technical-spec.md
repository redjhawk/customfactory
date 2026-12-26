# UC-CLCHECK-003: Learn the changelog work of the change from the technical specification

**Covers:** FR-CLCHECK-009, FR-CLCHECK-008

## Actor

Reader of the changelog-checks technical specification: a maintainer, or an agent that plans, implements or reviews work on this subject.

## Preconditions

- `docs/specifications/changelog-checks/technical.md` exists.
- `docs/RELEASING.md` says that a change leaves a `changelog.d/<n>.md` fragment and that the daily release writes the `CHANGELOG.md` entry and the `core/VERSION` bump.

## Main flow

1. The reader opens `docs/specifications/changelog-checks/technical.md` to find what the change does to the changelog and the version.
2. The reader reads the Documentation tier row, the Documentation section, the Files to change table and the row of the requirement realising FR-CLCHECK-008.
3. Each of these places names the `changelog.d/129.md` fragment as the change's changelog work.
4. The reader searches the specification for `1.3.2` and finds nothing.
5. Where the specification names `CHANGELOG.md` or `core/VERSION` as changelog work, it says the change leaves them unchanged.
6. The reader adds or reviews the fragment, and does not edit `CHANGELOG.md` or `core/VERSION` by hand.

## Alternative and error flows

- **3a. A place still names a `## 1.3.2` section or a `core/VERSION` bump as part of the change:** the specification contradicts `docs/RELEASING.md` and FR-CLCHECK-008, and the reader treats it as a defect to fix.

## Postconditions

- The specification and `docs/RELEASING.md` agree: the change adds a fragment, the daily release writes the entry and the version.
- No reader is told to edit `CHANGELOG.md` or bump `core/VERSION` directly.

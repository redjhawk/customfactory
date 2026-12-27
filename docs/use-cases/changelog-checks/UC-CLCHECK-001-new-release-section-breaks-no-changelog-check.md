# UC-CLCHECK-001: A new release section on top breaks no changelog check

**Covers:** FR-CLCHECK-001, FR-CLCHECK-002, FR-CLCHECK-003, FR-CLCHECK-006, FR-CLCHECK-007, FR-CLCHECK-008

## Actor

Maintainer of the factory, who releases a version and runs the offline tests (`tests/run.sh`).

## Preconditions

- `CHANGELOG.md` has a `## 0.11.2` section with the entry that #76's check looks for.
- Every changelog check in `tests/` names the version whose section it reads (its own section, the sections above a released version, or the whole file).

## Main flow

1. The maintainer adds a `## 0.12.0` section on top of `CHANGELOG.md`. Its text mentions none of the earlier changes.
2. The maintainer runs `tests/run.sh`.
3. #76's check reads the `## 0.11.2` section, from its heading to the next `## ` heading, and finds its entry.
4. Every other changelog check reads the section, or the sections above the released version, that its code names, or searches the whole file, and passes.
5. The guard against topmost-section reads passes: no check selects the first section by position, and checks that select a section by its version heading, read the sections above a named version, or search the whole file are not flagged.
6. The suite passes without any edit to the tests of earlier changes.

## Alternative and error flows

- **3a. The `## 0.11.2` section is removed or no longer has the entry:** #76's check fails, naming the version.
- **4a. A check names a version that has no section in `CHANGELOG.md`:** that check fails, naming the version.

## Postconditions

- Adding a release section never breaks the test of an earlier change.
- `CHANGELOG.md` has an entry saying that changelog checks read their own version's section and that the offline tests refuse one that reads the topmost section.

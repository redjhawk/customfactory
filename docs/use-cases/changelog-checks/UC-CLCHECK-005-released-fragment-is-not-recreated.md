# UC-CLCHECK-005: A released changelog fragment is not recreated

**Covers:** FR-CLCHECK-013, FR-CLCHECK-008, FR-CLCHECK-012

## Actor

Reader of the changelog-checks specifications: a maintainer, or an agent that plans, implements or reviews work on this subject.

## Preconditions

- Release v1.5.0 has consumed `changelog.d/129.md` into the `## 1.5.0` section of `CHANGELOG.md`; the fragment no longer exists.
- `docs/specifications/changelog-checks/functional.md` and `technical.md` exist.

## Main flow

1. The reader opens `functional.md` and `technical.md` of the subject to find what the change does to the changelog.
2. The reader finds that `changelog.d/129.md` holds the entry until the daily release turns it into a `CHANGELOG.md` section, and that v1.5.0 did so.
3. In `technical.md` the reader finds one sentence saying that v1.5.0 consumed the fragment and that `bash tools/release.sh check changelog.d/129.md` runs only while the fragment exists. The #217 test table says the same of the check.
4. The reader checks `CHANGELOG.md`, finds the entry in the 1.5.0 section, and does not recreate the fragment.
5. The reader does not run the `release.sh check` on the missing file.

## Alternative and error flows

- **2a. A line says in the present tense that the fragment exists, asks for it to be created, or presents the check as passing now:** the specification contradicts the released state, and the reader treats it as a defect to fix.
- **3a. A search of `technical.md` for `1.3.2` finds a match:** the reader treats it as a defect (UC-CLCHECK-004).

## Postconditions

- No reader recreates `changelog.d/129.md`, so the next daily release does not write the #129 entry a second time into `CHANGELOG.md`.
- The specifications and `CHANGELOG.md` agree: the entry sits in the 1.5.0 section.

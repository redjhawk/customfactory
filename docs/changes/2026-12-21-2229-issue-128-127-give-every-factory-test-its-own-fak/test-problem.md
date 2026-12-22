# Test problem: TC-023 needs a `CHANGELOG.md` edit that the `green` gate refuses

`tests/test-issues.test.sh:275-290` (TC-023, two checks) looks for the entry of this change in `CHANGELOG.md` only (`changelog_entry` reads `CHANGELOG.md`), and wants it under `Unreleased` or a version after 1.3.1.

This repository no longer lets a change write `CHANGELOG.md`: each change adds a fragment, `changelog.d/<issue>.md`, and the daily release turns the fragments into the `CHANGELOG.md` entry (`changelog.d/README.md`, `docs/RELEASING.md` step 1). The `green` gate (`.factory/local/gates.sh`) fails when `CHANGELOG.md` or `core/VERSION` changed. So:

- without a `CHANGELOG.md` edit, the two TC-023 checks fail (no section of `CHANGELOG.md` mentions fresh fake issues and #127/#128; the top sections are 1.3.3 and 1.3.2, about other changes);
- with the edit, the `green` gate fails.

No implementation can make both pass.

## Fix asked of the tests stage

Read the entry from the change's fragment instead: `changelog.d/128.md` holds `fresh`, `hand-picked`/`by hand`, `offline tests` and `#128`/`#127` in its `### Changes` section. Check that file (and, optionally, accept the same text in a `CHANGELOG.md` section after 1.3.1, so the test still passes after the daily release moves the fragment). Drop the "under the next release" check, or make it "the fragment exists in `changelog.d/` with a `Step:` first line", since a fragment is by construction unreleased.

The rest of TC-023's intent (FR-TESTISSUE-011: the change is recorded in the changelog with the issue reference) stays; the technical specification's "Documentation" and "Release" lines should name `changelog.d/128.md` instead of `CHANGELOG.md`.

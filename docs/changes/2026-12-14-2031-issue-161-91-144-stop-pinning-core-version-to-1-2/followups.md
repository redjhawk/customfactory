# Follow-ups of #161

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `docs/specifications/ai-requests/technical.md:151` (#161 section) says `CHANGEL

**Problem:** `docs/specifications/ai-requests/technical.md:151` (#161 section) says `CHANGELOG.md` and `core/VERSION` stay unchanged, and the change folder's `no-tests.md` says the same, but every merged change is a release (docs/RELEASING.md, `green` gate) and #161 shipped as patch 1.2.3.

**Suggested work:** list `CHANGELOG.md` and `core/VERSION` (patch release 1.2.3) under files to change for #161 in technical.md, and align the matching sentence in no-tests.md.

## R1-02 Problem:** `tests/ai-requests.test.sh:1205-1248` defines `release_problems` and tests it w

**Problem:** `tests/ai-requests.test.sh:1205-1248` defines `release_problems` and tests it with fixtures (TC-001..TC-008); these cases test test-only logic, adding ~40 lines to guard a two-line check.

**Suggested work:** consider reducing to the single real-repository check (version >= 1.2.2 via `sort -V`, 1.2.2 entry present) the next time this file is touched, or move the release check into a reusable script under `tools/` that the fixture cases then cover.

## R1-03 Problem:** `tests/ai-requests.test.sh:1250-1252` greps its own source for `add is "core/VE

**Problem:** `tests/ai-requests.test.sh:1250-1252` greps its own source for `add is "core/VERSION"`, built by string concatenation so it does not match itself; it checks text, not behaviour, and is hard to read.

**Suggested work:** drop the self-grep when the file is next revised; the floor check on the real `core/VERSION` already proves a later bump passes.

## R1-04 Problem:** `docs/FUNCTIONAL_SPECIFICATIONS.md:10`, the AI requests index line, ends with a

**Problem:** `docs/FUNCTIONAL_SPECIFICATIONS.md:10`, the AI requests index line, ends with a test-internal clause about not pinning `core/VERSION`, which is not functional behaviour of AI requests.

**Suggested work:** remove that clause from the index summary; FR-AIREQ-021 in `docs/specifications/ai-requests/functional.md` keeps the detail.

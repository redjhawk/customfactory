# Follow-ups of #129

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Changelog guard: catch a Node topmost read split over two statements

Issue: https://github.com/redjhawk/customfactory/issues/216

**Problem:** in `.mjs` files, `tests/changelog-guard.sh:41-56` tracks split variables only on lines that name `CHANGELOG.md`. `const text = readFileSync(new URL('../CHANGELOG.md', import.meta.url), 'utf8');` then `const top = text.split(/^## /m)[1];` is not reported.

**Suggested work:** record identifiers assigned from a `readFileSync(...CHANGELOG.md...)` line and treat `<identifier>.split(/^## /...)` as naming the changelog, then apply the existing indexed-split and variable rules. Add a TC-002 fixture for it, and update the known-limit paragraph of `docs/specifications/changelog-checks/technical.md:33`.

**If left as is:** A Node changelog check that reads CHANGELOG.md into a variable and splits it on the next line by position passes the guard, so a topmost read of the most common Node form can be merged and break on the next release section.

## R1-02 Changelog-checks technical spec: describe the changelog.d fragment, not a 1.3.2 bump

Issue: https://github.com/redjhawk/customfactory/issues/217

**Problem:** `docs/specifications/changelog-checks/technical.md` (lines 15, 51-52, 62, 84) says the change adds `## 1.3.2` to `CHANGELOG.md` and bumps `core/VERSION`; the change actually adds `changelog.d/129.md`.

**Suggested work:** change the Documentation tier row, the Documentation section, the Files to change row and TS-CLCHECK-005 to the `changelog.d/129.md` fragment, and drop the `core/VERSION` bump.

**If left as is:** The changelog-checks technical specification tells future readers and agents to edit CHANGELOG.md and bump core/VERSION directly, against the release rule of docs/RELEASING.md, which would collide with the daily release.

## R1-03 `tests/changelog-checks.test.sh:332-337`: the TC-009 source greps of `tests/static.test.sh

`tests/changelog-checks.test.sh:332-337`: the TC-009 source greps of `tests/static.test.sh` couple to its text; the behavioural checks at lines 339-359 already prove the check survives a new top section. Consider dropping the greps.

## R1-04 TC-014 (`tests/changelog-checks.test.sh:361-378`) inspects the source of eight test files

TC-014 (`tests/changelog-checks.test.sh:361-378`) inspects the source of eight test files for version literals. If the test case is revisited, rely on the guard run (TC-008) and the new-section suite run (TC-010) instead.

## R1-05 `tests/changelog-checks.test.sh:335,390` repeat the awk-counter regex of `tests/changelog-

`tests/changelog-checks.test.sh:335,390` repeat the awk-counter regex of `tests/changelog-guard.sh:29`. Keep a single copy by relying on the guard (TC-008).

## R1-06 `tests/changelog-checks.test.sh:319-320` extracts `changelog_section` from `tests/static.t

`tests/changelog-checks.test.sh:319-320` extracts `changelog_section` from `tests/static.test.sh` by layout. Consider testing #76's check by running `static.test.sh` on a modified changelog copy, as TC-010 does.

## R1-07 `tests/changelog-guard.sh:18-59`: split the shell and Node scanners or name the patterns (

`tests/changelog-guard.sh:18-59`: split the shell and Node scanners or name the patterns (`split_`, `vsliced`, `pre`) so each topmost-read form is easy to find.

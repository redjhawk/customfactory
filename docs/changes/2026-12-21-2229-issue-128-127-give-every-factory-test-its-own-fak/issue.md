# Issue #128 [#127] Give every factory test its own fake issue

Part of #127

**Outcome**
No two tests of the factory can share a fake issue, so a test never fails because another one ran before it.

**Situation**
The offline tests pick fake issue numbers by hand (`factory run 60`); some numbers are used twice (60, 27, 24). After merging #87, #79's TC-012 and #87's TC-034 both ran issue 60 and one broke the other.

**Visible behavior**
- The test helpers hand out a fresh fake issue on request; no two calls in one suite run return the same one.
- Every existing test uses it instead of a hand-picked number.
- The offline tests fail when a test picks a fake issue number by hand, naming the file and line and saying to ask for a fresh one.

**Decision rules**
1. Fresh issues are unique across the whole suite run.

**Acceptance examples**
- Two scenarios that both used issue 60 → each gets its own; both pass in any order.
- A new test writes `factory run 70` → the offline tests fail naming it.

**Feature path**
1. Run the whole offline suite → it passes.
2. Add a test with a hand-picked issue number → the suite fails naming it.

**Out of scope**
- Changelog checks: the sibling use case.

**Documentation**
- Where the factory documents its own tests (how to get a fake issue), and `CHANGELOG.md` entry.

**Depends on**
- #79 A pull request check that could not run sends the change back to implementation and stops it as a dependency


## Comments by trusted authors

### redjhawk at 2026-12-22T12:17:43Z

The test is wrong, not the gate. Since #195 (daily releases) a change's changelog entry is its fragment, `changelog.d/128.md`, until the daily release moves it into `CHANGELOG.md`; `.factory/local/prompts/tests.md` says a test of that entry reads `CHANGELOG.md` and `changelog.d/*.md` together, never the fragment alone nor the topmost section. Fix TC-023 in `tests/test-issues.test.sh` that way (no `Unreleased` section, no version after 1.3.1), and write the entry in `changelog.d/128.md`; leave `CHANGELOG.md` and `core/VERSION` untouched.

### redjhawk at 2026-12-22T18:22:16Z

The code stages may now write `changelog.d/*.md` (PR #202 merged into `main`: `FACTORY_CODE_PATHS` allows it instead of `CHANGELOG.md`). Resume the implementation and write `changelog.d/128.md` as you proposed.

### redjhawk at 2026-12-22T20:38:30Z

PR #194's checks passed, but `tests/test-issues.test.sh` took 33 minutes in CI (the whole suite ~45, against ~12 before): it runs the whole `tests/run.sh` nested three times. Every later pull request would then exceed the 30-minute wait of the merge stage. I set the change back to the `tests` stage on the branch, with the finding in `test-findings.md`: make that file take about as long as the others without weakening what TC-009, TC-010 and TC-021 prove.

### redjhawk at 2026-12-23T06:55:00Z

The technical specification is right: `tests/run.sh` needs the variable of the fresh fake issues and the guard step. They were lost because the tests stage resets `tests/run.sh` to `main` when it starts a round, and the round-3 TDD red commit did not make the edits again. Tests stage: make both edits to `tests/run.sh` again in this round, so they are locked with the tests, together with the fix of `test-findings.md` (`tests/test-issues.test.sh` must not run the whole suite three times).


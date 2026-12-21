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


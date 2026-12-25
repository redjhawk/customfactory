# Issue #129 [#127] Check each version's own changelog entry, never the topmost one

Part of #127

**Outcome**
Adding a release never breaks the test of an earlier change.

**Situation**
Checks read only the topmost `CHANGELOG.md` section (`awk '/^## / {n++} n == 1'`); #76's check in `tests/static.test.sh` broke when #79 added its own section, and #115 already fixed one such check.

**Visible behavior**
- Every changelog check reads the section of the version it belongs to.
- The offline tests fail when a check reads the topmost section, naming it.

**Decision rules**
1. A check names the version whose section it reads.

**Acceptance examples**
- A new `## 0.12.0` section on top → #76's check still passes (it reads `## 0.11.2`).
- A new test reads the topmost section → the offline tests fail naming it.

**Feature path**
1. Add a release section on top of the changelog → the offline suite still passes.

**Out of scope**
- Fake issues: the sibling use case.

**Documentation**
- `CHANGELOG.md` entry.

**Depends on**
- #79 A pull request check that could not run sends the change back to implementation and stops it as a dependency


## Comments by trusted authors

### redjhawk at 2026-12-23T20:43:34Z

The last run hit the 240-minute job timeout (GitHub reported it as cancelled, so the supervisor did not retry it). Please continue.

On the test problem the developer reported: in the tests stage, add the guard step the technical specification asks for to `tests/run.sh`, between the `done` of the loop over the listed tests and `echo "== supervisor"`:

```bash
echo "== changelog guard"; bash tests/changelog-guard.sh || rc=1
```

then lock the tests again and go on with the implementation.

### redjhawk at 2026-12-24T09:40:00Z

The last run (https://github.com/redjhawk/customfactory/actions/runs/51433804802) hit the 240-minute job timeout during `implement`, and GitHub reported it as cancelled, so the supervisor did not retry it. Please continue from `implement`: the locked tests are already on the branch.

### redjhawk at 2026-12-25T07:06:03Z

Continua please


# Locked test problem: tests/components.test.sh, "the last component merged closes the parent"

The technical specification of this change (docs/specifications/split-issue-closing/technical.md, "The pass and the run share one function", TS-SPLITCLOSE-006) has the run's `close_split_parent` call `supervisor.mjs --close-split <parent> --component <issue> --pr <pr>`. TC-003 in `tests/supervisor-split-closing.test.sh` checks this, and it passes. The supervisor reads the components' merged pull requests through `gh api graphql` (`closedByPullRequestsReferences`, the existing `pullRequestsOf`). It also reads the split issue's comments and events. When any of these reads fails, the split issue is "not checked" and stays open (FR-SPLITCLOSE-010).

The fake `gh` of `tests/components.test.sh` was written for the old shell check. It answers only `api repos/owner/repo/issues/<parent>/sub_issues?per_page=100`, with items `{number, state}`. For `api graphql`, `.../comments?...` and `.../events?...` it prints nothing and exits 0. The pull-request read therefore gets no JSON, the split issue is left unchecked, and `gh issue close <parent>` is never called:

```
a component's sub-issue
  FAIL the last component merged closes the parent
31 passed, 1 failed
```

The expected outcome is still right under the new rules. The run's component is merged by PR #12, and the other one (`SUB_APP`, closed) is closed without a merge, so the parent closes with 1 of 2 merged. Only the fake is incomplete. It needs to:

- answer `api graphql ... -F number=<n>` with `{"data":{"repository":{"issue":{"closedByPullRequestsReferences":{"nodes":[]}}}}}`, or with the merged pull request for the run's component;
- answer `api repos/owner/repo/issues/<parent>/comments?per_page=100&page=1` with `[]`.

The events are read only when an earlier split closing comment lists every component, so this fixture never reads them.

This test is not in this change's `tests.lock`, but it matches the locked test pattern, so the developer stage cannot edit it.

A second problem needs the spec stage, not the tests: TC-026 fails because `docs/GLOSSARY.md` (written only by the spec stage) does not say that use cases are not split issues. See `blocked.md` in this folder.

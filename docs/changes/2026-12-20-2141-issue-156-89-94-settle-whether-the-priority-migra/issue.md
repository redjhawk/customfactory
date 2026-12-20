# Issue #156 [#89 › #94] Settle whether the priority migration removes ai-dev from pull requests

**Problem:** `docs/specifications/priority-migration/functional.md:37` says 'Pull requests: never changed', and FR-PRIOMIG-007 speaks only of issues. `core/bin/priority-migration.sh:189-191`, technical.md step 6, TC-006 and `core/docs/UPDATING.md:205` remove ai-dev from pull requests too, and the notice counts them as issues (`priority-migration.sh:210`).

**Suggested work:** ask the owner. Then either amend the exclusion and FR-PRIOMIG-007 to include pull requests and change the notice to say 'issues and pull requests', or drop the `gh pr list` part along with TC-006's #44 expectation and the doc wording.

**If left as is:** The functional spec contradicts the shipped behaviour and its own test cases, and the notice counts pull requests as issues. A later change or review checked against FR-PRIOMIG-007 and the exclusion will flag or revert the PR removal.

Part of #94. From review finding R1-01 on #155 (`docs/changes/2026-12-14-0929-issue-94-89-migrate-a-project-to-request-priorit/followups.md`).

## Comments by trusted authors

### redjhawk at 2026-12-20T22:08:22Z

Should the priority migration remove the ai-dev label from pull requests (open and closed) as well as from issues? >> yes
B > one combined count


# Issue #157 [#89 › #94] Priority migration: the ranking agent cannot run in the factory-update workflow

**Problem:** `core/bin/priority-migration.sh:110` runs `claude`, but `templates/github/workflows/factory-update.yml` installs neither claude nor its token. In the workflow path every request without a priority ends up `no priority`.

**Suggested work:** say in `core/docs/UPDATING.md` (section 'From 1.1 to 1.2') and in the CHANGELOG upgrade notes that the workflow cannot run the ranking agent. Advise running `factory update` locally with `claude` signed in, or labelling the requests listed `no priority` by hand. Optionally, add a claude install step and the token to the update workflow template for later migrations.

**If left as is:** In projects updated by the factory-update workflow (the default path), every open request without a priority stays unlabelled, and its use cases are not launched until the owner labels it by hand. The documentation does not warn that this is the expected result in the workflow.

Part of #94. From review finding R1-02 on #155 (`docs/changes/2026-12-14-0929-issue-94-89-migrate-a-project-to-request-priorit/followups.md`).

## Comments by trusted authors


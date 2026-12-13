# Issue #76 [#67] Document in MONOREPOS.md that factory setup runs every component's project_setup

**Problem:** docs/MONOREPOS.md (step 6 at line 41, and the per-component list at line 36) does not say when a component's `project_setup` runs on the runner. The technical specification of #67 (docs/specifications/setup/technical.md:11 and :35) planned this sentence, but the change did not add it.

**Work:** add to docs/MONOREPOS.md that `factory setup` (the workflow's Prepare step) runs every component's `project_setup` in declaration order, each bound to its component, and stops at the first failure. Also mention that the top-level `project_setup` stays ignored, and that the gates.sh workaround is no longer needed.

**If left as is:** Owners of monorepos are never told that `factory setup` (the workflow's Prepare step) now runs every component's project_setup. They keep the `.factory/local/gates.sh` workaround from #67 and run each setup twice, or they leave dependency fetching out of project_setup.

Part of #67. From review finding R1-03 on #75 (`docs/changes/2026-12-04-2307-issue-67-factory-setup-runs-no-component-s-projec/followups.md`).

## Comments by trusted authors


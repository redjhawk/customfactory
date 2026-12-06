# Follow-ups of #67

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-03 Document in MONOREPOS.md that factory setup runs every component's project_setup

Issue: https://github.com/redjhawk/customfactory/issues/76

**Problem:** docs/MONOREPOS.md (step 6 at line 41, and the per-component list at line 36) does not say when a component's `project_setup` runs on the runner. The technical specification of #67 (docs/specifications/setup/technical.md:11 and :35) planned this sentence, but the change did not add it.

**Work:** add to docs/MONOREPOS.md that `factory setup` (the workflow's Prepare step) runs every component's `project_setup` in declaration order, each bound to its component, and stops at the first failure. Also mention that the top-level `project_setup` stays ignored, and that the gates.sh workaround is no longer needed.

**If left as is:** Owners of monorepos are never told that `factory setup` (the workflow's Prepare step) now runs every component's project_setup. They keep the `.factory/local/gates.sh` workaround from #67 and run each setup twice, or they leave dependency fetching out of project_setup.

## R1-04 tests/setup.test.sh:213 (TC-018): add `status_is 0 && marker_is "$(printf 'server\nlocator

tests/setup.test.sh:213 (TC-018): add `status_is 0 && marker_is "$(printf 'server\nlocator')"` next to the `toplevel` absence check. The test then proves the exclusion directly, and does not rely only on the absence of a line.

## R1-05 tests/setup.test.sh:225-231 (TC-020): the `bash -n` and shellcheck check duplicates the li

tests/setup.test.sh:225-231 (TC-020): the `bash -n` and shellcheck check duplicates the lint in tests/run.sh. Consider dropping it, or turning TC-020 into a pointer to tests/components.test.sh and tests/static.test.sh, as technical.md:57 maps it.

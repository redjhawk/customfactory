# Blocking review findings (round 2)

## R2-01 [spec] `tests/run.sh:19`

Requirement: technical.md lists the new `tests/priority-migration-docs.test.sh` as the check for TC-001 to TC-011 (FR-PRIOMIG-019 and FR-PRIOMIG-020). Problem: round 2 fixed R1-02 inside that file, but the same commit also removed `tests/priority-migration-docs.test.sh` from the test loop in `tests/run.sh`. On main the file was never in the loop, so after this pull request `tests/run.sh` never runs it. CI (`.github/workflows/ci.yml:19`), `release.yml` and `auto-release.yml` only call `tests/run.sh`, so none of TC-001 to TC-011, including the narrowed TC-005 negation check, is checked anywhere. Only the `bash -n` syntax pass and shellcheck still touch the file. A broken UPDATING.md section or CHANGELOG entry would still pass CI. Nothing in triage-r1 asked for this change. Fix: put `tests/priority-migration-docs.test.sh` back in the loop at `tests/run.sh:19`, after `tests/priority-migration.test.sh`.

Triage: Confirmed: `git diff main -- tests/run.sh` is empty and the loop at tests/run.sh:19 does not list tests/priority-migration-docs.test.sh, so CI (which only calls tests/run.sh) never runs TC-001 to TC-011. tests/run.sh does not match the locked test-file pattern, so the developer adds the entry.

## R2-02 [standards] `tests/run.sh:19`

The loop of offline tests no longer lists tests/priority-migration-docs.test.sh. Round 1 had it; the change since then removed it, so the file now equals main for this line. The new docs test (TC-001 to TC-012) therefore does not run under `tests/run.sh`, which is the documented command for all offline tests. Add `tests/priority-migration-docs.test.sh` back to the `for t in ...` list.

Triage: Same defect as R2-01: tests/priority-migration-docs.test.sh exists but is missing from the `for t in ...` list at tests/run.sh:19. One fix resolves both.


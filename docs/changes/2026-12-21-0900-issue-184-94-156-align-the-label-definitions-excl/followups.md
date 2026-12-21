# Follow-ups of #184

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** `docs/changes/2026-12-21-0900-issue-184-94-156-align-the-label-definitions-excl

**Problem:** `docs/changes/2026-12-21-0900-issue-184-94-156-align-the-label-definitions-excl/no-use-cases.md` says the change 'adds no requirement', but `docs/specifications/priority-migration/functional.md` adds FR-PRIOMIG-024.

**Suggested work:** next time a stage records 'no use cases', keep the record in line with the requirements the specification stage added (here: mention FR-PRIOMIG-024, covered by UC-PRIOMIG-003).

## R1-03 Problem:** TC-006 in `tests/priority-migration-label-definitions.test.sh:137-141` reruns t

**Problem:** TC-006 in `tests/priority-migration-label-definitions.test.sh:137-141` reruns two test files that `tests/run.sh` already runs, so failures are reported twice and the test depends on their `FAIL` output format.

**Suggested work:** drop the loop and let `tests/run.sh` be the TC-006 check, as `docs/specifications/priority-migration/technical.md` (Change #184, test files table) already says.

## R1-04 Problem:** `tests/priority-migration-label-definitions.test.sh` (lines 34-98) matches whol

**Problem:** `tests/priority-migration-label-definitions.test.sh` (lines 34-98) matches whole phrases of `functional.md` and plants about ten edited copies, so a later rewording of the spec breaks the test.

**Suggested work:** match fewer anchors (the three label names, 'pull requests', FR-PRIOMIG-007) and keep only the planted copies that guard real regressions (old wording, contradictory line).

## R2-01 Problem:** `tests/priority-migration.test.sh:1167` (`label_calls`) and the fake gh at line

**Problem:** `tests/priority-migration.test.sh:1167` (`label_calls`) and the fake gh at line 114 treat a DELETE on `repos/<o>/<r>/issues/<n>/labels/<name>` (removing a label from one issue) as a change to the label definition, and the fake then deletes the definition from labels.json. A migration that removes labels through the REST API would fail #184 TC-004 for the wrong reason.

**Suggested work:** anchor both patterns to the definition route: `(^| )/?repos/[^/ ]+/[^/ ]+/labels/` in `label_calls` and `^/?repos/[^/]+/[^/]+/labels/([^/]+)$` in the fake gh; optionally add a planted per-issue REST removal that must not count.

## R2-03 Problem:** the fake gh in `tests/priority-migration.test.sh` writes the label-delete and l

**Problem:** the fake gh in `tests/priority-migration.test.sh` writes the label-delete and label-rename jq filters twice: in the `api` branch (lines 114-121) and in the `label delete`/`label edit` cases (lines 176-183).

**Suggested work:** extract two helpers in the fake (`drop_label NAME`, `rename_label NAME NEWNAME`) and call them from both branches.

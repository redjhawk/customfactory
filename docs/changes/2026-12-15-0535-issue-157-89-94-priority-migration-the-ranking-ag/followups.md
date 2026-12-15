# Follow-ups of #157

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `core/docs/UPDATING.md:211` says "every open request without a priority". It do

**Problem:** `core/docs/UPDATING.md:211` says "every open request without a priority". It does not clearly include a request that had both `priority:high` and `priority:low`, which also goes to the ranking agent (line 204, TO_RANK in `core/bin/priority-migration.sh`).

**Suggested work:** Use the wording of FR-PRIOMIG-019, "every open request that needs the ranking agent (no priority label, or both old ones)".

## R1-03 Problem:** `tests/priority-migration.test.sh:798` repeats the negation regex NEG_RUN of `t

**Problem:** `tests/priority-migration.test.sh:798` repeats the negation regex NEG_RUN of `tests/priority-migration-docs.test.sh:44`, so a change to the wording rules has to be made in both files.

**Suggested work:** Share the regex through a small helper sourced by both tests, or keep the prose check in the docs test only and let TC-012 check only the behaviour and that the shipped file matches the repository copy.

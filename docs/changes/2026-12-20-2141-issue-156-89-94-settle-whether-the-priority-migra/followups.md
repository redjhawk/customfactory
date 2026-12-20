# Follow-ups of #156

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Align the label-definitions exclusion of the priority migration spec with ai-dev removal f

Issue: https://github.com/redjhawk/customfactory/issues/184

**Problem:** `docs/specifications/priority-migration/functional.md:34` says `ai-dev`, `priority:high` and `priority:low` are 'not deleted from the repository; only removed from issues'. Since #156, `ai-dev` is also removed from pull requests (Scope line 25, line 37, line 62, FR-PRIOMIG-007).

**Suggested work:** reword line 34 to say that the label definitions are not deleted from the repository, and that the labels are removed only from issues (and, for `ai-dev`, from pull requests). Do not change the code or tests.

**If left as is:** The functional spec keeps contradicting itself: a later change or review checked against the exclusion on line 34 may flag or revert the removal of ai-dev from pull requests, which is the mismatch #156 set out to remove.

## R1-02 Re-wrap the header comment at `core/bin/priority-migration.sh:8` to the width of the surro

Re-wrap the header comment at `core/bin/priority-migration.sh:8` to the width of the surrounding lines, moving 'request, opens an AI ...' onto line 9.

## R1-03 Move the `commands` and `ai_dev_problems` helpers in `tests/priority-migration-docs.test.s

Move the `commands` and `ai_dev_problems` helpers in `tests/priority-migration-docs.test.sh` (around line 227) up to the helper block next to `section_of`, `paragraphs` and `all_of`.

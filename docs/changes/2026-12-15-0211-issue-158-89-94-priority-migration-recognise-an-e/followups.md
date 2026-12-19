# Follow-ups of #158

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `CREATED` in `core/bin/priority-migration.sh:139` repeats the first line of the

**Problem:** `CREATED` in `core/bin/priority-migration.sh:139` repeats the first line of the body written by `open_ai_request` in `core/bin/lib.sh:530`.

**Suggested work:** keep that first-line text in one shared constant or helper in `lib.sh` and use it in both places, or at least add a comment at `lib.sh:530` saying that `priority-migration.sh` matches this line.

## R1-02 Problem:** the `holder` jq filter in `core/bin/priority-migration.sh:143-145` combines the

**Problem:** the `holder` jq filter in `core/bin/priority-migration.sh:143-145` combines the `Work: #<n>` match and the creation-line match in one long nested expression.

**Suggested work:** give each condition a jq `def` (e.g. `names_work`, `created_for`) and combine the two by name.

## R1-03 Problem:** `tests/priority-migration.test.sh` near line 505 (TC-108), and again at TC-110,

**Problem:** `tests/priority-migration.test.sh` near line 505 (TC-108), and again at TC-110, repeats inline the jq count of open AI requests with a given title, which `open_ai_titled_count` already does.

**Suggested work:** define `open_ai_titled_count` with the other helpers, before its first use, and call it in TC-108 and TC-110.

## R1-04 Problem:** `refuse_ai_edits` in `tests/priority-migration.test.sh:779` depends on the fake

**Problem:** `refuse_ai_edits` in `tests/priority-migration.test.sh:779` depends on the fake GitHub numbering AI requests from 500, and `refuse_links` lists issue numbers by hand.

**Suggested work:** add a switch to the fake `gh` (e.g. `refuse-edit-ai`) that refuses body edits and sub-issue links of any issue labelled `type:ai-request`, and use it instead of the number range.

## R2-01 Fix TS-PRIOMIG-011 traceability to FR-PRIOMIG-021

Issue: https://github.com/redjhawk/customfactory/issues/176

**Problem:** `docs/specifications/priority-migration/technical.md:107` lists `FR-PRIOMIG-019, FR-PRIOMIG-009` for TS-PRIOMIG-011; after the merge of main, #158's requirement was renumbered to FR-PRIOMIG-021 (heading at line 55 and testcases.md already use it). FR-PRIOMIG-019 is #157's UPDATING.md requirement.

**Suggested work:** change line 107 to `FR-PRIOMIG-021, FR-PRIOMIG-009`.

**If left as is:** FR-PRIOMIG-021 stays covered by no TS-* entry and TS-PRIOMIG-011 points at an unrelated requirement, so anyone changing FR-PRIOMIG-019 or tracing FR-PRIOMIG-021 is led to the wrong technical section.

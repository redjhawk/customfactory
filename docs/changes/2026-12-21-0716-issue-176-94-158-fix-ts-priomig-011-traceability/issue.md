# Issue #176 [#94 › #158] Fix TS-PRIOMIG-011 traceability to FR-PRIOMIG-021

**Problem:** `docs/specifications/priority-migration/technical.md:107` lists `FR-PRIOMIG-019, FR-PRIOMIG-009` for TS-PRIOMIG-011; after the merge of main, #158's requirement was renumbered to FR-PRIOMIG-021 (heading at line 55 and testcases.md already use it). FR-PRIOMIG-019 is #157's UPDATING.md requirement.

**Suggested work:** change line 107 to `FR-PRIOMIG-021, FR-PRIOMIG-009`.

**If left as is:** FR-PRIOMIG-021 stays covered by no TS-* entry and TS-PRIOMIG-011 points at an unrelated requirement, so anyone changing FR-PRIOMIG-019 or tracing FR-PRIOMIG-021 is led to the wrong technical section.

Part of #158. From review finding R2-01 on #167 (`docs/changes/2026-12-15-0211-issue-158-89-94-priority-migration-recognise-an-e/followups.md`).

## Comments by trusted authors


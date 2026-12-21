# Test cases for #176

The change corrects one traceability line in `docs/specifications/priority-migration/technical.md`. The behaviour of FR-PRIOMIG-021 itself is unchanged and stays proved by the existing cases in `docs/changes/2026-12-15-0211-issue-158-89-94-priority-migration-recognise-an-e/testcases.md` (TC-102 to TC-109). The cases below prove the traceability. They are offline bash checks over the Markdown file (a new `tests/*.test.sh`).

| ID | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-001 | FR-PRIOMIG-021 | unit | Given `docs/specifications/priority-migration/technical.md`. When the line that starts with `- **TS-PRIOMIG-011**` is read. Then it ends with `FR-PRIOMIG-021, FR-PRIOMIG-009.` and the file has exactly one such line. | the entry is found by its TS ID, not by line number |
| TC-002 | FR-PRIOMIG-021 | unit | Given the same file. When the TS-PRIOMIG-011 line is read. Then it does not contain `FR-PRIOMIG-019`. | FR-PRIOMIG-019 (the `UPDATING.md` note of #157) must not trace to the recognition section; the TS-PRIOMIG-009 line that lists it is untouched |
| TC-003 | FR-PRIOMIG-021 | unit | Given the same file. When the lines that start with `- **TS-` are searched for `FR-PRIOMIG-021`. Then exactly one entry, TS-PRIOMIG-011, lists it, and the section heading `### Recognising an earlier AI request (#158, FR-PRIOMIG-021)` is still present. | the requirement is covered by a TS entry, and the heading and the entry name the same ID |

# Technical note for #176

Subject `priority-migration`. `docs/specifications/priority-migration/technical.md` line 107 (TS-PRIOMIG-011) now traces to `FR-PRIOMIG-021, FR-PRIOMIG-009` (was `FR-PRIOMIG-019`). Documentation only; no other line changes.

- Tiers (scripts, supervisor, prompts, skills, templates, persistence, contract, components): not affected. No refactoring, no migration, nothing hard to undo.
- No new TS ID: TS-PRIOMIG-011 stays the only entry for FR-PRIOMIG-021 (TC-003 requires exactly one).
- Tests: new `tests/priority-migration-traceability.test.sh` implements TC-001, TC-002, TC-003 by grepping the file by TS ID (`^- \*\*TS-PRIOMIG-011\*\*`), never by line number.
- Files to change: `docs/specifications/priority-migration/technical.md` (done), `tests/priority-migration-traceability.test.sh` (new).

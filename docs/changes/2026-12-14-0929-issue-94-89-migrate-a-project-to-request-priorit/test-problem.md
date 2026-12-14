# Locked tests that contradict each other

The implementation passes every test of this change (`tests/priority-migration.test.sh`: 45/45; `tests/static.test.sh` #94 TC-026). Two older tests of the suite now fail because of what this change's own locked tests require. The tests stage must reconcile them; no implementation can satisfy both.

## 1. `tests/supervisor-priority.test.sh` TC-038 (from #90) vs this change's TC-001 and TC-026

TC-038 runs `grep -rnE 'priority:(high|low)' core README.md skills templates` and fails on any match. This change requires those words inside `core/`:

- `tests/static.test.sh` #94 TC-026 requires `core/docs/UPDATING.md`'s 1.2 section to contain `priority:high` and `priority:low` and a by-hand `gh issue edit … --remove-label` procedure (FR-PRIOMIG-018).
- `tests/priority-migration.test.sh` TC-001 requires the notice line `#10 must: was priority:high`, printed by `core/bin/priority-migration.sh`, which must also read and remove those labels (FR-PRIOMIG-002, 004). The installer runs the script from the release's `core/bin/`, as the technical specification says.

Current failure:

```
FAIL TC-038 core/, README.md, skills/ and templates/ no longer mention priority:high or priority:low
  core/docs/UPDATING.md:216, 217 (the by-hand procedure TC-026 asks for)
  core/bin/priority-migration.sh:8, 87, 88 (the mapping FR-PRIOMIG-004 asks for)
```

Suggested fix: TC-038 excludes the migration's own files, `core/bin/priority-migration.sh` and the "From 1.1 to 1.2" section of `core/docs/UPDATING.md` (for example `grep --exclude=priority-migration.sh`, and the UPDATING.md section filtered out as the #94 TC-026 awk extracts it).

## 2. `tests/run-summary.test.sh` TC-025 (two checks) reads the newest CHANGELOG.md section

```
FAIL TC-025 the changelog's newest section mentions the run summary
FAIL TC-025 the changelog's newest section mentions the stage durations
```

It takes `awk '/^## / {n++} n == 1' CHANGELOG.md`, the topmost entry, and expects it to speak of the run summary and of durations. Every release must add its entry at the top (project rule, `green` gate), so the 1.2.0 entry of this change, about the priority migration, breaks it; it passed on the base branch only because the 1.1.0 entry happened to contain "job summary" and "for the duration". This breaks the `factory-testing-rules` rule "the entry under test, not the latest". Suggested fix: find the entry of the run summary by its version (0.15.0, `changelog_section CHANGELOG.md 0.15.0` as `tests/static.test.sh` does) instead of the topmost one.

Everything else in `tests/run.sh` passes (shellcheck, every other bash test file, 132/132 node tests).

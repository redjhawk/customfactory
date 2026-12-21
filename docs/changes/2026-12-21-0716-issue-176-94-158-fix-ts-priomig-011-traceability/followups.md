# Follow-ups of #176

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-01 Problem:** `only_011_covers_021` in `tests/priority-migration-traceability.test.sh:41` mat

**Problem:** `only_011_covers_021` in `tests/priority-migration-traceability.test.sh:41` matches the full heading text, so renaming the heading breaks the test although the trace stays right.

**Suggested work:** when TC-003 is next touched, match a `###` heading that contains `FR-PRIOMIG-021` instead of the whole text (and relax TC-003's wording accordingly).

## R1-02 Problem:** `tests/priority-migration-traceability.test.sh:91-95` greps `tests/priority-mig

**Problem:** `tests/priority-migration-traceability.test.sh:91-95` greps `tests/priority-migration.test.sh` for `expect "TC-10x ` strings, coupling the file to a sibling test's naming without proving behaviour.

**Suggested work:** drop the guard and leave test inventory to the traceability gates.

## R1-03 Problem:** `traces_to_021` in `tests/priority-migration-traceability.test.sh:26` requires

**Problem:** `traces_to_021` in `tests/priority-migration-traceability.test.sh:26` requires the exact suffix `FR-PRIOMIG-021, FR-PRIOMIG-009.`; a reordered or extended correct list would fail.

**Suggested work:** if TC-001 is revised, check that both IDs are listed rather than the exact ending.

## R1-04 Problem:** FR-PRIOMIG-021 in `docs/specifications/priority-migration/functional.md:136` en

**Problem:** FR-PRIOMIG-021 in `docs/specifications/priority-migration/functional.md:136` ends with a process note ("This is #158's requirement: ... never to FR-PRIOMIG-019") that the 'Traceability (#176)' section already states.

**Suggested work:** remove that sentence from the FR so the requirement states behaviour only.

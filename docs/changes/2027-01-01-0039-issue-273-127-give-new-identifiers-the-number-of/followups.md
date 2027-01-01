# Follow-ups of #273

Non-blocking review findings. Issues were opened only for those with a named consequence.

## R1-02 Problem:** the comment above `ID_TOKEN`/`ID_TAIL` (core/bin/gates.sh:10-14) does not say w

**Problem:** the comment above `ID_TOKEN`/`ID_TAIL` (core/bin/gates.sh:10-14) does not say which readings of an ambiguous token are accepted. For example, `FR-X-2026-01` counts as issue-numbered, and a subject ending in digits is fine because only the tail is tested.

**Suggested work:** add one line to the comment that names these cases, so nobody loosens `ID_TAIL` later.

## R2-01 Guard digit-first subjects in identifier grammar (spec and test)

Issue: https://github.com/redjhawk/customfactory/issues/298

**Problem:** `docs/specifications/issue-identifiers/technical.md:20` documents `ID_TOKEN='(FR|UC|TS)-[A-Z][A-Z0-9-]*[A-Z0-9]'`, but `core/bin/gates.sh:13` and `:27` use `[A-Z0-9]` so that existing IDs with a digit-first subject (`FR-2FA-001`) stay valid. `tests/gates.test.sh` has no digit-first case, so nothing guards this.

**Suggested work:** change line 20 of the technical specification to `(FR|UC|TS)-[A-Z0-9][A-Z0-9-]*[A-Z0-9]` and say that a subject may start with a digit. Add a gate test with a subject such as `FR-2FA-001` (and `FR-2FA-273-01`) read by `requirement_ids`, `gate_usecases`, `gate_testcases` and `requirements_kept`.

**If left as is:** The technical specification documents the pattern that caused the round-1 regression, and no test uses a digit-first subject. A later change to the identifier grammar that follows the spec would break existing IDs like `FR-2FA-001` again, and no test would catch it.

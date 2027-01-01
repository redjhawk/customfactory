# Issue #298 [#127 › #273] Guard digit-first subjects in identifier grammar (spec and test)

**Problem:** `docs/specifications/issue-identifiers/technical.md:20` documents `ID_TOKEN='(FR|UC|TS)-[A-Z][A-Z0-9-]*[A-Z0-9]'`, but `core/bin/gates.sh:13` and `:27` use `[A-Z0-9]` so that existing IDs with a digit-first subject (`FR-2FA-001`) stay valid. `tests/gates.test.sh` has no digit-first case, so nothing guards this.

**Suggested work:** change line 20 of the technical specification to `(FR|UC|TS)-[A-Z0-9][A-Z0-9-]*[A-Z0-9]` and say that a subject may start with a digit. Add a gate test with a subject such as `FR-2FA-001` (and `FR-2FA-273-01`) read by `requirement_ids`, `gate_usecases`, `gate_testcases` and `requirements_kept`.

**If left as is:** The technical specification documents the pattern that caused the round-1 regression, and no test uses a digit-first subject. A later change to the identifier grammar that follows the spec would break existing IDs like `FR-2FA-001` again, and no test would catch it.

Part of #273. From review finding R2-01 on #297 (`docs/changes/2027-01-01-0039-issue-273-127-give-new-identifiers-the-number-of/followups.md`).

## Comments by trusted authors


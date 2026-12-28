# Blocking review findings about the tests (round 2)

## R2-01 [spec] `core/bin/gates.sh:65`

FR-REQKEEP-017 and UC-REQKEEP-005 A1 cover a requirement 'already deleted or emptied on the branch when the implement stage started'. The round-1 fix (R1-01) records IMPLEMENT_START in stage_implement and reads it through implement_start in requirements_kept, start_specifications and restore_specifications. No test covers it: tests/ never mentions IMPLEMENT_START or implement_start, and TC-025/TC-026 still put the owner's change before the TDD red commit only. If someone puts `ref=$(test_ref)` back, or sets IMPLEMENT_START before sync_base, every test still passes. Triage R1-01 asked for such a test. Suggested fix, for the test author: add a gates test, or an e2e test through stage_implement, in which the owner empties or deletes a requirement in a commit after the TDD red commit (base branch not moved, so sync_base makes no commit). requirements_kept must pass with IMPLEMENT_START at that commit and fail with it unset. Add a matching case where restore_specifications puts back the owner's version, not the version at test_ref.

Triage: Confirmed: IMPLEMENT_START (core/bin/factory.sh:765) and implement_start (core/bin/gates.sh:64-65), the round-1 fix for FR-REQKEEP-017 / UC-REQKEEP-005 A1, appear in no file under tests/, and the existing cases put the owner's change before the TDD red commit, so reverting to test_ref or setting IMPLEMENT_START at the wrong point passes every test. The requirement's case is unproven, which triage R1-01 already asked the test author to cover.


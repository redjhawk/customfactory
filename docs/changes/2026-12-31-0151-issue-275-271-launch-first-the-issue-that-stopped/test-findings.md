# Blocking review findings about the tests (round 1)

## R1-02 [spec] `tests/supervisor-awaited-issue.test.sh:215`

TC-001..TC-004, TC-039 and TC-041 claim to cover FR-AWAITED-001 ("from a split issue to its open sub-issues"). Their fixture F1 labels the split issue #151 `factory:tickets`, which is not a stage label. A real split by component carries `factory:split` (core/bin/factory.sh:398), and that is the case in the issue's example. With #151 labelled `factory:split`, the implementation stops the walk at #151 and launches #230 instead of #242. The suite still passes, so it does not prove the requirement for split issues as the factory makes them. Suggested fix: add a case, or change F1, so that #151 carries `factory:split` and expect #242 to be launched.

Triage: Confirmed: fixture F1 labels the split issue `factory:tickets` (tests/supervisor-awaited-issue.test.sh:207,215,624), which is not a stage label, so the suite never exercises a split issue as the factory makes it (`factory:split`) and passes while R1-01's bug stands.


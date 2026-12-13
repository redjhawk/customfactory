# Blocking review findings about the tests (round 2)

## R2-01 [spec] `core/bin/supervisor.mjs:802`

Requirement: FR-LAUNCH-014 / FR-QUEUEPRIO keep the FACTORY_MAX_ACTIVE limit; technical.md now says `free` is FACTORY_MAX_ACTIVE minus the busy decisions minus the issues `recentlyLaunched` removes. Problem: the fix for blocking finding R1-01 changes only main() (lines 798-807, 830), and no test proves it. The TC-006 cases in tests/supervisor-priority.test.sh:349-377 use a single candidate (#120), so they pass with or without the fix: the old code also left #120 out because `recentlyLaunched` removed it. No case has a second ready candidate while #120's run is queued with FACTORY_MAX_ACTIVE=1, and no case checks the queue line `queue: 1 of 1 in development`. Evidence (from reading the tests, not from running them): no existing case seems to fail if `busy` is reverted to `decisions.filter((d) => d.busy).length`. Suggested fix: add a case with two ready candidates, MAX=1, #120's run queued and no stage label, that expects no launch and the queue line `queue: 1 of 1 in development`. If the test files are locked for this change, track it as a follow-up.

Triage: Confirmed: the R1-01 fix (supervisor.mjs:802 adds `fresh.skipped.length` to `busy`) has no test. The TC-006 cases in tests/supervisor-priority.test.sh:349-377 use only #120, which `recentlyLaunched` already removed before the fix, so they pass whether or not the fix is there. Nothing guards the FACTORY_MAX_ACTIVE limit that a blocking finding was raised for.


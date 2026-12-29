# Blocking review findings about the tests (round 1)

## R1-02 [spec] `core/bin/lib.sh:417`

TS-UPDRETRY-002 / FR-UPDRETRY-001, 014: the feature only works if new stops and give-ups record the version (`stop_marker` here and `giveUp(repo, issue, d, installed)` in supervisor.mjs). No test checks either: tests/update-retry.test.sh builds the `factory-stop` and `give-up` markers by hand (`with_version`, line 116-120), and no test asserts that a give-up posted by a real pass carries `"version":"1.6.0"` or that `stop_marker` writes `version` from `$FACTORY_BIN/../VERSION` (and leaves it out when unreadable, and lets the extra object win). If either line regressed, every stop would be 'unknown version' and nothing would ever be retried, while the whole suite stays green. Suggested fix: add a case that sources lib.sh with a temporary FACTORY_BIN/../VERSION and checks the marker JSON, and an integration case where a pass gives up and the posted give-up marker contains the installed version.

Triage: The write side of TS-UPDRETRY-002 has no test: `stop_marker` (core/bin/lib.sh:414-422) and the give-up marker posted by `giveUp(..., installed)` add `version`, but tests/update-retry.test.sh and tests/supervisor.test.mjs build markers with the version by hand (`with_version`, `withVersion`). If either writer regressed, every stop would have an unknown version, no update retry would ever happen (FR-UPDRETRY-001), and the suite would stay green.


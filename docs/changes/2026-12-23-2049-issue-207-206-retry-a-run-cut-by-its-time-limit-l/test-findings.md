# Blocking review findings about the tests (round 2)

## R2-01 [standards] `core/bin/supervisor.mjs:235`

The R1-01 fix (skip a zero-time `0001-01-01T00:00:00Z` start/end and an end before the start in `jobMinutes`) has no test: the round changed no file under tests/, and the triage asked for none to be left out. The regression that motivated it can come back unnoticed. Suggested fix: add a `jobMinutes` case in the supervisor unit tests with `startedAt: '0001-01-01T00:00:00Z'` and one with an end before the start, both expecting `undefined`.

Triage: Confirmed: the jobMinutes tests (tests/supervisor.test.mjs:1103-1108) use only null, missing and garbage times, never `0001-01-01T00:00:00Z` (how gh writes an unset time) or an end before the start. TC-011 (FR-TIMELIMIT-007, start or end absent) therefore does not prove its case on the input gh really emits; the round-1 bug passed every test and the fix at core/bin/supervisor.mjs:236 could regress unnoticed.


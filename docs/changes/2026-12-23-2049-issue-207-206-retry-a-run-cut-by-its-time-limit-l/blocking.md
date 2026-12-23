# Blocking review findings (round 1)

## R1-01 [spec] `core/bin/supervisor.mjs:232`

Issue decision rule 3: "A run cancelled by hand is never relaunched by the supervisor". TS-TIMELIMIT-004 / FR-TIMELIMIT-007 also say that unknown job times count as cancelled by hand. `jobMinutes` only drops timestamps that `Date.parse` cannot read. `gh run view --json jobs` serialises Go `time.Time` fields, and an unset field comes out as `0001-01-01T00:00:00Z`, which `Date.parse` reads as a finite date. So a job that the owner cancelled before it ever started on a runner (it is listed, but `startedAt` is the zero time) gets a duration of about 1e9 minutes. `cutByLimit` then returns true, and the supervisor relaunches the hand-cancelled run three times and then repairs it, which breaks rule 3. Suggested fix: in `jobMinutes`, skip a job whose start or end is not after the epoch (for example `Date.parse(x) > 0`) or whose end is before its start. Add a `jobMinutes` unit case with `startedAt: '0001-01-01T00:00:00Z'` that expects `undefined`.

Triage: jobMinutes (core/bin/supervisor.mjs:230-235) only filters non-finite results; gh's `run view --json jobs` exports Go time.Time fields, so an unset start or end comes out as `0001-01-01T00:00:00Z`, which Date.parse reads as a finite date. An unset startedAt then yields ~1e9 minutes, cutByLimit returns true and a hand-cancelled run is relaunched, breaking decision rule 3 and FR-TIMELIMIT-007 (unknown times count as cancelled by hand). The existing tests only use null/missing/garbage values, never the zero time gh actually emits.


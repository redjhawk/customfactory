# Blocking review findings about the tests (round 2)

## R2-01 [spec] `tests/testing-rules.test.sh:239`

R1-02 is not fixed. TC-006 says the check runs the tests 'in reverse order', and the new case is meant to fail only in that run. Traced through `author_run`: the author's run (line 107) leaves `records.json` = [a]. `keep_fixtures` copies it aside and runs the suite once. In that run, 'a new store lists no records' fails, and 'an added record is found by its id' throws `duplicate-id` before `writeFileSync`. So `records.json` is not rewritten, it is not newer than the stamp, and it is kept as a 'fixture'. Every `fresh` then puts [a] back, and the check fails at the first `tests_pass` (scenario.sh:71), long before the reverse loop (scenario.sh:77). A check without the reverse loop still passes every TC-006 case. Suggested fix: once the next finding (fixture detection) is fixed, the leftover is no longer restored. Then make sure this case really reaches the reverse loop, for example by asserting that check.log names the failing test from the reverse run, or by giving the case a pair that passes the whole run and the alone runs from a truly clean workspace.

Triage: Confirmed by tracing. The author's run (tests/testing-rules.test.sh:107) leaves records.json = [a]. During keep_fixtures (scenario.sh:45) the second test throws duplicate-id before writeFileSync, so records.json is not newer than the stamp and is kept. fresh then restores it, and the check fails at the first tests_pass (scenario.sh:71), not in the reverse loop (scenario.sh:77). A check without the reverse loop would still pass every TC-006 case, so R1-02 is still unproven.

## R2-03 [spec] `evals/scenarios/skill-testing-rules-independent-tests/scenario.sh:51`

R1-01 (blocking, fixed in code) asked for an offline TC-006 case whose good test reads a fixture file under tests/fixtures/ and passes the check. No such case was added. `author_run` can only write one file, so nothing proves that `keep_fixtures` + `fresh` keep the author's static fixture, and nothing shows the run's data file is dropped. Reverting `fresh` to the round-1 version would pass every test. Suggested fix: let `author_run` take an extra fixture file (path and content), and add a passing TC-006 case in which each test copies tests/fixtures/records.json to its own temp file. Also add a failing case in which a leftover data file must not be kept.

Triage: Confirmed. None of the TC-006 cases (tests/testing-rules.test.sh:234-241) writes a static fixture. author_run (line 94) writes only one file. So nothing proves that the author's fixture under tests/ is kept, or that a leftover data file is dropped. Reverting fresh to its round-1 version, or keeping every leftover, would still pass every case.


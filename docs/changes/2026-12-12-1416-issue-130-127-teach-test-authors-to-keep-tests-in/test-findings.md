# Blocking review findings about the tests (round 1)

## R1-02 [spec] `tests/testing-rules.test.sh:218`

TC-006 says the check runs the tests 'in reverse order' and that 'a test depending on another's data fails the alone or reverse run'. The only negative cases are DEPENDENT_STORE_TEST, which the run-alone loop already catches, and SINGLE_STORE_TEST. Nothing exercises the reverse-order loop (scenario.sh:55-56): a check without it would pass every TC-006 case here. The reverse run only adds coverage for a test whose leftovers break an earlier test, for example A expects an empty default `records.json` and B adds a record to it without cleaning up. That suite passes in order and each test passes alone, but it fails in reverse. Suggested fix: add a fails_check case with such a pair, both using `openStore()` on its default file, so the reverse-order branch is proven able to fail.

Triage: TC-006 requires the check to run the tests in reverse order, and to fail a test that depends on another's data in the alone or reverse run. Its negative cases (DEPENDENT_STORE_TEST, SINGLE_STORE_TEST) fail earlier, in the run-alone loop or the count check. A check without the reverse loop (scenario.sh:54-56) would pass every TC-006 case in tests/testing-rules.test.sh, so that part of the case is unproven.


# Blocking review findings about the tests (round 1)

## R1-02 [spec] `tests/priority-migration-docs.test.sh:44`

TC-005 must prove that "no sentence says or suggests that the workflow gives requests a priority". NEGATED counts any sentence containing `local`, `locally`, `instead` or `unlike` as negated. So a wrong sentence such as "Unlike a local update, the factory-update workflow runs the ranking agent" or "In the workflow the ranking agent gives the priorities instead" passes the check, and the planted-sentence test only plants a sentence that has none of these words. Suggested fix: count a sentence as negated only when a negation (`not`, `cannot`, `never`, `neither`/`nor`, `n't`) applies to the run, for example by requiring NEG_RUN, or `neither ... nor` with `claude`. Also add a planted positive sentence that contains `local` or `instead`.

Triage: TC-005 says that every mention of the ranking agent in the workflow must be negated (`cannot`, `does not`, `not`). But NEGATED at tests/priority-migration-docs.test.sh:45 also accepts `local`, `locally`, `instead`, `unlike` and `without`. So a wrong sentence like 'Unlike a local update, the factory-update workflow runs the ranking agent' passes, and the planted POSITIVE sentence contains none of these words. The test does not prove the negative case.


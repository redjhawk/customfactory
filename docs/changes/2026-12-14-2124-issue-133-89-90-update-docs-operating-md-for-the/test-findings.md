# Blocking review findings about the tests (round 2)

## R2-01 [spec] `tests/supervisor-priority.test.sh:553`

The fix for R1-01 helps but leaves a gap. FR-QUEUEPRIO-019 and TC-004 require the page to say that a request with two or more priority labels launches nothing. The new check `page_line ... 'two or more' 'launch'` only requires both words on one line. It passes on docs/OPERATING.md:18 ('...two or more priority labels has none of its use cases launched...'), but it would also pass on the opposite statement, e.g. 'A request with two or more priority labels launches its use cases by age'. So the test still does not prove the negative part of the requirement. Suggested fix: add a pattern for the negation, e.g. `page_line 'that two or more priority labels launch nothing' 'two or more' 'launch' '(none|nothing|no |not)'`. The current page still matches that, through 'none'.

Triage: Confirmed at tests/supervisor-priority.test.sh:553: `page_line ... 'two or more' 'launch'` only checks that both words are on one line. It would pass on a page that says requests with two or more labels do launch. FR-QUEUEPRIO-019 and TC-004 require the page to say they launch nothing, so the test does not prove that part of its case. docs/OPERATING.md:18 is correct ('has none of its use cases launched'), so the fix is in the test only: add a negation pattern such as '(none|nothing|no |not)'. The current page already matches it.


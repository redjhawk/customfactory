# Blocking review findings about the tests (round 1)

## R1-01 [spec] `tests/supervisor-priority.test.sh:551`

TC-004 says: "`conflicting priority labels` with two or more labels launching nothing". The test only checks that the literal `conflicting priority labels` appears (page_lacks). A page that lists the reason without saying that two or more priority labels launch nothing would still pass, so the check proves less than TC-004 asks (FR-QUEUEPRIO-019: "that two or more priority labels launch nothing"). The current page does say it ("A request with two or more priority labels has none of its use cases launched until you keep one"), so this is not a defect in the doc. Suggested fix: add a check such as `add page_line 'that two or more priority labels launch nothing' 'two or more' 'launch'`.

Triage: Confirmed at tests/supervisor-priority.test.sh:551: the TC-004 block checks only the literal 'conflicting priority labels'. FR-QUEUEPRIO-019 and TC-004 also require that two or more priority labels launch nothing, so a page that names the reason without saying this would still pass. The test does not prove its case. The current page is correct, so only the test needs to change.


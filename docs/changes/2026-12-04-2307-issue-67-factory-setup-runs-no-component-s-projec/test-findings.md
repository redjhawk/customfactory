# Blocking review findings about the tests (round 1)

## R1-02 [spec] `tests/setup.test.sh:183`

TC-015: "the failure is not masked by `set -e` contexts or a following success". The locator setup here is `false; echo after-false >>"$MARK"; return 1`: it ends with an explicit `return 1`, so the test passes even though `false` did not stop the function (the marker gets `after-false` and nobody checks it). It would pass with the errexit-masking implementation described on lib.sh:146. Make the function end with a success after the failing command (`false; echo after-false >>"$MARK"`, with no `return 1`) and assert `failed && error_names locator` and that the marker does not contain `after-false`. Note: this file is locked after the tests stage, so this needs a tests round.

Triage: tests/setup.test.sh:183 ends locator's project_setup with an explicit `return 1`, so TC-015 passes even with the errexit masking of R1-01. It does not prove what testcases.md says TC-015 covers: a failure not masked by `set -e` contexts or a following success. The function should end with a success after `false`, and the test should assert failure, the error naming locator, and no `after-false` in the marker.


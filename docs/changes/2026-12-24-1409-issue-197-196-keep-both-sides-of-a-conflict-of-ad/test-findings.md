# Blocking review findings about the tests (round 2)

## R2-01 [standards] `core/bin/mergeboth.sh:73`

The round 1 fixes for R1-01 (CRLF markers) and R1-02 (a data line equal to a marker, e.g. `=======`) add `marker_size`, the `--marker-size` merge and the CR-tolerant awk, but tests/base-merge.test.sh gains no case for either: its only changes are the rename case and the `unset`. factory-testing-rules: a behaviour fixed after review needs a test that fails without the fix. Add a CRLF locked file and a locked file with a `=======` line to the TC-0xx cases, and expect the keep-both result without markers (or a stop for the unsafe case).

Triage: The round 1 fixes for the blocking data-integrity findings R1-01 (CRLF markers) and R1-02 (a data line equal to a marker) are in core/bin/mergeboth.sh:57 and :72-75 and :92, but tests/base-merge.test.sh has no CRLF case and no case with a `=======` line in a locked file (its only `=======` uses are the marker check and the merge-agent stub). Nothing proves that FR-BASEMERGE-002 and FR-BASEMERGE-007 hold for these inputs, and the fix could regress without any test failing.


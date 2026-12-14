# Test cases: #161 stop pinning core/VERSION to 1.2.2

All cases live in `tests/ai-requests.test.sh`, replacing the literal check of `core/VERSION` (the `#144 TC-003` line that expects `1.2.2`). The check is written as a function of a version string and a changelog text, so a case can feed it fixtures without touching the real `core/VERSION`. The `## 1.2.2` CHANGELOG section check stays as it is and is not a case of this change.

Version fixtures are literals chosen by the test (not read from the repository). `release_problems <version> <changelog text>` stands for the check the test runs; it reports a problem text, or nothing.

| TC | Covers | Level | Given | When | Then | Corner cases |
|----|--------|-------|-------|------|------|--------------|
| TC-001 | FR-AIREQ-021, UC-AIREQ-010 | unit | `core/VERSION` fixture `1.2.2`, CHANGELOG fixture whose top section is `## 1.2.2` with a base-bug sub-issue line | the check runs | no problem is reported | the release itself still passes |
| TC-002 | FR-AIREQ-021, UC-AIREQ-010 | unit | version `1.3.0`, CHANGELOG with `## 1.3.0` above the `## 1.2.2` section that links the base bug | the check runs | no problem is reported | minor bump; the literal `1.2.2` is not required |
| TC-003 | FR-AIREQ-021, UC-AIREQ-010 | unit | version `1.2.10`, CHANGELOG with `## 1.2.10` above `## 1.2.2` | the check runs | no problem is reported | numeric, not lexical, comparison (`1.2.10` is above `1.2.2`) |
| TC-004 | FR-AIREQ-021, UC-AIREQ-010 | unit | version `2.0.0`, CHANGELOG with `## 2.0.0` above `## 1.2.2` | the check runs | no problem is reported | major bump |
| TC-005 | FR-AIREQ-021, UC-AIREQ-010 | unit | version `1.2.1`, CHANGELOG with the `## 1.2.2` section | the check runs | a problem is reported that names `1.2.2` as the minimum | below the release fails |
| TC-006 | FR-AIREQ-021, UC-AIREQ-010 | unit | version `1.2.0`, and version `0.15.1` | the check runs for each | a problem is reported for each | older releases; fewer parts than the floor in the comparison |
| TC-007 | FR-AIREQ-021 | unit | version empty (missing or blank `core/VERSION`), and version `1.3.0\n` with trailing whitespace | the check runs for each | a problem for the empty version; no problem for the padded `1.3.0` | invalid input; whitespace is trimmed |
| TC-008 | FR-AIREQ-021 | unit | version `1.3.0`, CHANGELOG lacking any `## 1.2.2` section or whose `## 1.2.2` section does not say the base bug is linked / a sub-issue | the check runs | a problem is reported that the 1.2.2 entry is missing | the CHANGELOG requirement is kept, version bump does not hide a deleted entry |
| TC-009 | FR-AIREQ-021, UC-AIREQ-010 | integration | the real repository files `core/VERSION` and `CHANGELOG.md` | the test file runs (`bash tests/ai-requests.test.sh`) | its final line reports 0 failed, and `tests/ai-requests.test.sh` contains no check that compares `core/VERSION` to the literal `1.2.2` with equality (grep for the old expectation text finds nothing) | the real run passes at today's version and keeps passing after a later bump |
